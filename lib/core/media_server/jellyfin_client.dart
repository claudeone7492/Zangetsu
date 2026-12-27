import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import 'media_server_api.dart';
import 'media_server_models.dart';

/// Talks to one Jellyfin (or Emby) server.
///
/// Only the calls the browse screens need are here: sign in, the libraries,
/// what is inside one, and how to get an item's bytes. The upstream VyseTV
/// layer carries a great deal more (trickplay, Live TV, play queues, watch
/// reports); none of it is needed to find something and watch it, and every
/// extra call is another thing to keep working against old servers.
class JellyfinClient implements MediaServerApi {
  JellyfinClient({
    required this.baseUrl,
    required this.deviceId,
    this.token,
    http.Client? httpClient,
  }) : _http = httpClient ?? http.Client();

  /// The server's address with any trailing slash removed.
  final String baseUrl;

  /// This install's identity, reported on every request. Jellyfin keeps one
  /// session per (device, user), so it must not change between launches.
  final String deviceId;
  final String? token;
  final http.Client _http;

  static const _client = 'Zangetsu';
  static const _version = '1.0.0';
  static const _timeout = Duration(seconds: 15);

  /// The header Jellyfin expects on every call: who is asking, and with which
  /// token once signed in.
  static String authorization({
    required String deviceId,
    String? token,
    String device = 'Android',
  }) {
    final head =
        'MediaBrowser Client="$_client", Device="$device", '
        'DeviceId="$deviceId", Version="$_version"';
    return token == null || token.isEmpty ? head : '$head, Token="$token"';
  }

  Map<String, String> get _headers => {
    'Authorization': authorization(deviceId: deviceId, token: token),
    'Accept': 'application/json',
  };

  Uri _uri(String path, [Map<String, String>? query]) {
    final base = Uri.parse('$baseUrl$path');
    if (query == null || query.isEmpty) return base;
    return base.replace(queryParameters: {...base.queryParameters, ...query});
  }

  /// What a server says about itself before anyone signs in: its name, its
  /// version and its id. Also the cheapest way to tell whether an address is a
  /// media server at all.
  static Future<MediaServer> probe({
    required String url,
    required String deviceId,
    http.Client? httpClient,
  }) async {
    final clean = url.trim().replaceAll(RegExp(r'/+$'), '');
    final client = JellyfinClient(
      baseUrl: clean,
      deviceId: deviceId,
      httpClient: httpClient,
    );
    final json = await client._get('/System/Info/Public');
    final name = json['ServerName'] as String?;
    if (name == null) {
      throw const MediaServerException(
        "That address answered, but it isn't a Jellyfin server.",
      );
    }
    return MediaServer(
      id: json['Id'] as String? ?? clean,
      kind: MediaServerKind.jellyfin,
      name: name,
      url: clean,
      userId: '',
      userName: '',
      token: '',
      version: json['Version'] as String? ?? '',
    );
  }

  /// Signs in and answers a server ready to browse. The token it mints belongs
  /// to [deviceId], so signing out later must revoke it with the same one.
  static Future<MediaServer> signIn({
    required String url,
    required String username,
    required String password,
    required String deviceId,
    http.Client? httpClient,
  }) async {
    final server = await probe(url: url, deviceId: deviceId, httpClient: httpClient);
    final client = JellyfinClient(
      baseUrl: server.url,
      deviceId: deviceId,
      httpClient: httpClient,
    );
    final json = await client._post('/Users/AuthenticateByName', {
      'Username': username,
      'Pw': password,
    });
    final accessToken = json['AccessToken'] as String?;
    final user = json['User'] as Map<String, Object?>?;
    if (accessToken == null || accessToken.isEmpty || user == null) {
      throw const MediaServerException(
        'The server accepted the sign-in but sent no token back.',
      );
    }
    return server.copyWith(
      token: accessToken,
      userId: user['Id'] as String? ?? '',
      userName: user['Name'] as String? ?? username,
    );
  }

  /// The view the user is allowed to see, as libraries.
  @override
  Future<List<MediaLibrary>> libraries(MediaServer server) async {
    final json = await _get('/Users/${server.userId}/Views');
    final items = (json['Items'] as List<Object?>? ?? const []);
    return [
      for (final raw in items)
        if (raw is Map<String, Object?>)
          MediaLibrary(
            id: raw['Id'] as String? ?? '',
            name: raw['Name'] as String? ?? '',
            kind: libraryKindOf(raw['CollectionType'] as String?),
            imageTag: _tag(raw),
          ),
    ].where((l) => l.id.isNotEmpty).toList();
  }

  /// Children of [parentId] — the films of a library, the seasons of a series,
  /// the episodes of a season — as cards.
  @override
  Future<List<MediaItem>> children(
    MediaServer server,
    String parentId, {
    Set<String> types = const {'Movie', 'Series'},
    String sortBy = 'SortName',
    int limit = 300,
  }) async {
    final json = await _get(
      '/Users/${server.userId}/Items',
      {
        'ParentId': parentId,
        'IncludeItemTypes': types.join(','),
        'Recursive': 'true',
        'SortBy': sortBy,
        'SortOrder': 'Ascending',
        'Limit': '$limit',
        'Fields': 'Overview,RunTimeTicks,ParentId,SeriesId,SeasonId,IndexNumber,'
            'ParentIndexNumber,ProductionYear,PrimaryImageAspectRatio',
      },
    );
    return _itemsOf(json);
  }

  /// What the user was in the middle of, newest first.
  @override
  Future<List<MediaItem>> resume(MediaServer server, {int limit = 24}) async {
    final json = await _get('/UserItems/Resume', {
      'userId': server.userId,
      'Limit': '$limit',
      'MediaTypes': 'Video',
    });
    return _itemsOf(json);
  }

  /// The next episode of every series the user is part-way through.
  @override
  Future<List<MediaItem>> nextUp(MediaServer server, {int limit = 24}) async {
    final json = await _get('/Shows/NextUp', {
      'userId': server.userId,
      'Limit': '$limit',
    });
    return _itemsOf(json);
  }

  /// One item, by id, with the fields the detail screen shows.
  @override
  Future<MediaItem> item(MediaServer server, String id) async {
    final json = await _get('/Users/${server.userId}/Items/$id');
    return _itemOf(json);
  }

  /// The server's own search: what it holds whose name matches [term].
  ///
  /// Searching on the server rather than filtering a list here is what keeps
  /// the answer to what this account may see, and it reaches titles far past the
  /// first page a library grid loads. An empty [term] asks nothing of the
  /// server and answers nothing.
  @override
  Future<List<MediaItem>> search(
    MediaServer server,
    String term, {
    Set<String> types = const {'Movie', 'Series'},
    int limit = 60,
  }) async {
    final trimmed = term.trim();
    if (trimmed.isEmpty) return const [];
    final json = await _get('/Items', {
      'userId': server.userId,
      'searchTerm': trimmed,
      'IncludeItemTypes': types.join(','),
      'Recursive': 'true',
      'Limit': '$limit',
      'Fields': 'Overview,RunTimeTicks,SeriesId,IndexNumber,ParentIndexNumber,'
          'ProductionYear,PrimaryImageAspectRatio,UserData',
    });
    return _itemsOf(json);
  }

  /// The seasons of [seriesId], lowest first, so a series can be browsed one
  /// season at a time instead of as every episode it ever had.
  @override
  Future<List<MediaItem>> seasons(MediaServer server, String seriesId) async {
    final json = await _get('/Shows/$seriesId/Seasons', {
      'userId': server.userId,
      'Fields': 'Overview,PrimaryImageAspectRatio',
    });
    final items = _itemsOf(json);
    items.sort((a, b) => (a.seasonNumber ?? 0).compareTo(b.seasonNumber ?? 0));
    return items;
  }

  /// Every episode of [seriesId], or of one season when [seasonId] is given.
  @override
  Future<List<MediaItem>> episodes(
    MediaServer server,
    String seriesId, {
    String? seasonId,
  }) async {
    final query = <String, String>{
      'userId': server.userId,
      'Fields': 'Overview,RunTimeTicks,SeriesId,SeasonId,IndexNumber,'
          'ParentIndexNumber,PrimaryImageAspectRatio,UserData',
    };
    if (seasonId != null) query['seasonId'] = seasonId;
    final json = await _get('/Shows/$seriesId/Episodes', query);
    final items = _itemsOf(json);
    items.sort((a, b) {
      final s = (a.seasonNumber ?? 0).compareTo(b.seasonNumber ?? 0);
      return s != 0 ? s : (a.episodeNumber ?? 0).compareTo(b.episodeNumber ?? 0);
    });
    return items;
  }

  /// How to play [itemId]: the file itself when the server says the player can
  /// take it as it is, a transcode otherwise.
  ///
  /// Jellyfin answers `PlaybackInfo` with its sources and its verdict. A static
  /// stream is preferred — it is the original quality and costs the server
  /// nothing — but only for containers ExoPlayer reads natively; anything else
  /// is asked for as HLS, which it always can.
  /// The channels a tuner hands the server. Jellyfin answers `TvChannel`
  /// items; the program on air comes with them when `Fields` asks for it, and
  /// is folded into the item's overview so a row can show it under the name.
  @override
  Future<List<MediaItem>> liveChannels(MediaServer server, {int limit = 200}) async {
    final json = await _get('/LiveTv/Channels', {
      'userId': server.userId,
      'Limit': '$limit',
      'EnableImages': 'true',
      'Fields': 'CurrentProgram',
    });
    return [
      for (final item in _itemsOf(json))
        MediaItem(
          id: item.id,
          name: item.name,
          type: 'Video',
          overview: item.overview,
          imageTag: item.imageTag,
          runTime: item.runTime,
        ),
    ];
  }

  /// What is on now, across every channel.
  @override
  Future<List<MediaItem>> livePrograms(MediaServer server, {int limit = 200}) async {
    final json = await _get('/LiveTv/Programs', {
      'userId': server.userId,
      'Limit': '$limit',
      'IsAired': 'false',
      'HasAired': 'false',
      'EnableImages': 'false',
      'SortBy': 'StartDate',
    });
    return _itemsOf(json);
  }

  @override
  Future<PlaybackTarget> playbackTarget(
    MediaServer server,
    String itemId, {
    Duration? startAt,
  }) async {
    final info = await _post(
      '/Items/$itemId/PlaybackInfo',
      {
        'UserId': server.userId,
        'StartTimeTicks': startAt == null ? null : '${startAt.inMicroseconds * 10}',
        'IsPlayback': true,
        'AutoOpenLiveStream': true,
      },
      userId: server.userId,
    );
    final sources = (info['MediaSources'] as List<Object?>? ?? const [])
        .whereType<Map<String, Object?>>()
        .toList();
    final source = sources.isEmpty ? null : sources.first;
    final sourceId = source?['Id'] as String?;
    final container = ((source?['Container'] as String?) ?? '').toLowerCase();
    final direct = (source?['SupportsDirectPlay'] as bool?) ?? false;
    final canDirect = direct && const {'mp4', 'm4v', 'mov', 'webm'}.contains(container);

    final ticks = startAt == null ? null : '${startAt.inMicroseconds * 10}';
    if (canDirect) {
      return PlaybackTarget(
        url: _uri(
          '/Videos/$itemId/stream',
          {
            'static': 'true',
            'mediaSourceId': ?sourceId,
            'api_key': server.token,
          },
        ).toString(),
        headers: _headers,
        hls: false,
        mediaSourceId: sourceId,
      );
    }
    return PlaybackTarget(
      url: _uri('/Videos/$itemId/master.m3u8', {
        'MediaSourceId': ?sourceId,
        'VideoCodec': 'h264',
        'AudioCodec': 'aac',
        'MaxWidth': '1920',
        'MaxHeight': '1080',
        'VideoBitrate': '12000000',
        'AudioBitrate': '192000',
        'TranscodingMaxAudioChannels': '2',
        'StartTimeTicks': ?ticks,
        'api_key': server.token,
      }).toString(),
      headers: _headers,
      hls: true,
      mediaSourceId: sourceId,
    );
  }

  /// A poster or backdrop's address. The token goes in the header (see
  /// [authorizationFor]) rather than the query string, so it stays out of image
  /// cache keys and proxy logs.
  @override
  Uri imageUrl(String itemId, {int width = 400}) => _uri(
    '/Items/$itemId/Images/Primary',
    {'maxWidth': '$width', 'quality': '90'},
  );

  /// The headers an image request needs for [server].
  @override
  Map<String, String> imageHeaders(MediaServer server) => {
    'Authorization': authorization(deviceId: deviceId, token: server.token),
  };

  /// Marks [itemId] watched or unwatched, so the browse screens and the
  /// server's own apps agree.
  @override
  Future<void> setPlayed(MediaServer server, String itemId, bool played) async {
    final path = '/Users/${server.userId}/PlayedItems/$itemId';
    if (played) {
      await _send('POST', path);
    } else {
      await _send('DELETE', path);
    }
  }

  /// Tells the server what playback is doing, which is what makes its
  /// "Continue watching" row move and its played flags settle.
  ///
  /// [position] is how far in playback has reached. Every path here answers an
  /// empty body; the server's side of the bargain — advancing the resume point,
  /// clearing it at the end — is its own.
  @override
  Future<void> reportPlayback(
    MediaServer server,
    String itemId, {
    required PlaybackReport report,
    Duration position = Duration.zero,
    String? mediaSourceId,
  }) async {
    final body = <String, Object?>{
      'ItemId': itemId,
      'PositionTicks': position.inMicroseconds * 10,
      'MediaSourceId': ?mediaSourceId,
    };
    switch (report) {
      case PlaybackReport.started:
        await _send('POST', '/Sessions/Playing', body: body);
      case PlaybackReport.progress:
        await _send('POST', '/Sessions/Playing/Progress', body: body);
      case PlaybackReport.paused:
        await _send('POST', '/Sessions/Playing/Progress', body: {
          ...body,
          'IsPaused': true,
        });
      case PlaybackReport.stopped:
        await _send('POST', '/Sessions/Playing/Stopped', body: {
          ...body,
          'Failed': false,
        });
    }
  }

  @override
  void close() => _http.close();

  // ── transport ─────────────────────────────────────────────────────────────

  Future<Map<String, Object?>> _get(
    String path, [
    Map<String, String>? query,
  ]) => _send('GET', path, query: query);

  Future<Map<String, Object?>> _post(
    String path,
    Map<String, Object?> body, {
    String? userId,
  }) => _send(
    'POST',
    path,
    query: userId == null ? null : {'userId': userId},
    body: body,
  );

  Future<Map<String, Object?>> _send(
    String method,
    String path, {
    Map<String, String>? query,
    Map<String, Object?>? body,
  }) async {
    final uri = _uri(path, query);
    final request = http.Request(method, uri)..headers.addAll(_headers);
    if (body != null) {
      request.headers['Content-Type'] = 'application/json';
      request.body = jsonEncode(
        {...body}..removeWhere((_, value) => value == null),
      );
    }
    final http.Response response;
    try {
      final streamed = await _http.send(request).timeout(_timeout);
      response = await http.Response.fromStream(streamed);
    } on TimeoutException {
      throw MediaServerException(
        "The server at ${uri.host} didn't answer in time.",
      );
    } on SocketException {
      throw MediaServerException("Couldn't reach the server at ${uri.host}.");
    } on http.ClientException {
      throw MediaServerException("Couldn't reach the server at ${uri.host}.");
    }
    return _decode(response);
  }

  Map<String, Object?> _decode(http.Response response) {
    if (response.statusCode == 401 || response.statusCode == 403) {
      throw MediaServerException(
        'The server turned the sign-in down. Check the username and password.',
        statusCode: response.statusCode,
      );
    }
    if (response.statusCode == 404) {
      throw MediaServerException(
        'The server has nothing at that address.',
        statusCode: 404,
      );
    }
    if (response.statusCode >= 400) {
      throw MediaServerException(
        'The server answered ${response.statusCode}.',
        statusCode: response.statusCode,
      );
    }
    if (response.body.isEmpty) return const {};
    try {
      final decoded = jsonDecode(response.body);
      return decoded is Map<String, Object?> ? decoded : {'Items': decoded};
    } on FormatException {
      throw const MediaServerException(
        "The server answered something that isn't JSON — is that address a "
        'Jellyfin server?',
      );
    }
  }

  static String? _firstTag(Object? tags) =>
      tags is List && tags.isNotEmpty && tags.first is String
      ? tags.first as String
      : null;

  static String? _tag(Map<String, Object?> raw) {
    final tags = raw['ImageTags'];
    if (tags is Map && tags['Primary'] is String) return tags['Primary'] as String;
    return null;
  }

  List<MediaItem> _itemsOf(Map<String, Object?> json) {
    final items = json['Items'] as List<Object?>? ?? const [];
    return [
      for (final raw in items)
        if (raw is Map<String, Object?>) _itemOf(raw),
    ];
  }

  MediaItem _itemOf(Map<String, Object?> raw) {
    final userData = raw['UserData'] as Map<String, Object?>?;
    final ticks = raw['RunTimeTicks'];
    final position = userData?['PlaybackPositionTicks'];
    final type = raw['Type'] as String? ?? '';
    final index = raw['IndexNumber'] as num?;
    final parentIndex = raw['ParentIndexNumber'] as num?;
    return MediaItem(
      id: raw['Id'] as String? ?? '',
      name: raw['Name'] as String? ?? '',
      type: type,
      seriesId: raw['SeriesId'] as String?,
      seriesName: raw['SeriesName'] as String?,
      seasonId: raw['SeasonId'] as String?,
      // A Season reports its own number as IndexNumber; an episode's season is
      // in ParentIndexNumber.
      seasonNumber: (parentIndex ?? (type == 'Season' ? index : null))?.toInt(),
      episodeNumber: index?.toInt(),
      year: (raw['ProductionYear'] as num?)?.toInt(),
      overview: raw['Overview'] as String?,
      runTime: ticks is num ? Duration(microseconds: ticks ~/ 10) : null,
      imageTag: _tag(raw),
      backdropTag: _firstTag(raw['BackdropImageTags']),
      played: userData?['Played'] as bool? ?? false,
      resumePosition: position is num && position > 0
          ? Duration(microseconds: position ~/ 10)
          : null,
    );
  }
}
