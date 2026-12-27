import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'media_server_api.dart';
import 'media_server_models.dart';

/// Talks to Plex: the PIN sign-in, the account's servers, the libraries, what
/// is inside one, and how to get an item's bytes.
///
/// Plex differs from Jellyfin in three ways that shape this file. It answers
/// XML unless asked for JSON, so every request sends `Accept: application/json`.
/// A token is minted against plex.tv rather than the server, and is then valid
/// on every server the account can see. And a playable item's file lives under
/// a `Media/Part` with its own key, so a direct play is that key plus the token
/// rather than an item-shaped URL.
class PlexClient implements MediaServerApi {
  PlexClient({
    required this.deviceId,
    this.serverUrl = '',
    this.token,
    http.Client? httpClient,
  }) : _http = httpClient ?? http.Client();

  /// This install's identity; Plex calls it the client identifier. The PIN it
  /// mints is bound to it, so it must not change between launches.
  final String deviceId;
  final String serverUrl;
  final String? token;
  final http.Client _http;

  static const product = 'Zangetsu';
  static const _version = '1.0.0';
  static const _plexTv = 'https://plex.tv';
  static const _timeout = Duration(seconds: 15);

  Map<String, String> _headers([String? bearer]) => {
    'Accept': 'application/json',
    'X-Plex-Product': product,
    'X-Plex-Version': _version,
    'X-Plex-Platform': 'Android',
    'X-Plex-Client-Identifier': deviceId,
    if ((bearer ?? token) != null && (bearer ?? token)!.isNotEmpty)
      'X-Plex-Token': (bearer ?? token)!,
  };

  Uri _uri(String path, [Map<String, String>? query]) {
    final base = Uri.parse('${_clean(serverUrl)}$path');
    if (query == null || query.isEmpty) return base;
    return base.replace(queryParameters: {...base.queryParameters, ...query});
  }

  static String _clean(String url) => url.trim().replaceAll(RegExp(r'/+$'), '');

  // ── sign-in ───────────────────────────────────────────────────────────────

  /// Starts a PIN sign-in: the id to poll with, the four characters to show,
  /// and the address to open so the user can approve it on any device.
  static Future<PlexPin> requestPin({
    required String deviceId,
    http.Client? httpClient,
  }) async {
    final client = PlexClient(deviceId: deviceId, httpClient: httpClient);
    final json = await client._plexTvJson('POST', '/api/v2/pins?strong=true');
    final id = (json['id'] as num?)?.toInt();
    final code = json['code'] as String?;
    if (id == null || code == null) {
      throw const MediaServerException(
        "plex.tv didn't answer with a sign-in code. Try again.",
      );
    }
    return PlexPin(
      id: id,
      code: code,
      link: Uri.parse(
        'https://app.plex.tv/auth#?clientID=${Uri.encodeQueryComponent(deviceId)}'
        '&code=${Uri.encodeQueryComponent(code)}'
        '&context%5Bdevice%5D%5Bproduct%5D=${Uri.encodeQueryComponent(product)}',
      ),
    );
  }

  /// The account token once the PIN has been approved, or null while it has not.
  static Future<String?> pollPin({
    required int id,
    required String deviceId,
    http.Client? httpClient,
  }) async {
    final client = PlexClient(deviceId: deviceId, httpClient: httpClient);
    final json = await client._plexTvJson('GET', '/api/v2/pins/$id');
    final token = json['authToken'] as String?;
    return token == null || token.isEmpty ? null : token;
  }

  /// The servers this account can reach, best connection first.
  static Future<List<PlexServerRef>> servers({
    required String token,
    required String deviceId,
    http.Client? httpClient,
  }) async {
    final client = PlexClient(deviceId: deviceId, httpClient: httpClient);
    final raw = await client._plexTvJson(
      'GET',
      '/api/v2/resources?includeHttps=1&includeRelay=1',
      bearer: token,
    );
    return PlexServerRef.listOf(raw);
  }

  // ── browse ────────────────────────────────────────────────────────────────

  @override
  Future<List<MediaLibrary>> libraries(MediaServer server) async {
    final json = await _get('/library/sections', server);
    final dirs = _container(json)['Directory'] as List<Object?>? ?? const [];
    return [
      for (final raw in dirs.whereType<Map<String, Object?>>())
        MediaLibrary(
          id: (raw['key'] ?? '').toString(),
          name: (raw['title'] as String?) ?? '',
          kind: _libraryKind(raw['type'] as String?),
        ),
    ].where((l) => l.id.isNotEmpty).toList();
  }

  static LibraryKind _libraryKind(String? type) => switch (type) {
    'movie' => LibraryKind.movies,
    'show' => LibraryKind.shows,
    'artist' => LibraryKind.music,
    'photo' => LibraryKind.mixed,
    _ => LibraryKind.unknown,
  };

  @override
  Future<List<MediaItem>> children(
    MediaServer server,
    String parentId, {
    Set<String> types = const {'Movie', 'Series'},
    String sortBy = 'SortName',
    int limit = 300,
  }) async {
    final json = await _get('/library/sections/$parentId/all', server, {
      'X-Plex-Container-Start': '0',
      'X-Plex-Container-Size': '$limit',
    });
    final items = _itemsOf(json, server);
    return [
      for (final i in items)
        if (types.contains(i.type) || i.type == 'Season') i,
    ];
  }

  @override
  Future<List<MediaItem>> resume(MediaServer server, {int limit = 24}) async {
    final json = await _get('/library/onDeck', server, {
      'X-Plex-Container-Start': '0',
      'X-Plex-Container-Size': '$limit',
    });
    return _itemsOf(json, server);
  }

  @override
  Future<List<MediaItem>> nextUp(MediaServer server, {int limit = 24}) async {
    // Plex's onDeck is exactly "the next episode of what you are watching".
    final json = await _get('/library/onDeck', server, {
      'X-Plex-Container-Start': '0',
      'X-Plex-Container-Size': '$limit',
    });
    final items = _itemsOf(json, server);
    return [
      for (final i in items)
        if (i.type == 'Episode') i,
    ];
  }

  @override
  Future<MediaItem> item(MediaServer server, String id) async {
    final json = await _get('/library/metadata/$id', server);
    final items = _itemsOf(json, server);
    if (items.isEmpty) {
      throw const MediaServerException("Plex couldn't find that title.");
    }
    return items.first;
  }

  @override
  Future<List<MediaItem>> search(
    MediaServer server,
    String term, {
    Set<String> types = const {'Movie', 'Series'},
    int limit = 60,
  }) async {
    final trimmed = term.trim();
    if (trimmed.isEmpty) return const [];
    final json = await _get('/hubs/search', server, {
      'query': trimmed,
      'limit': '$limit',
    });
    final hubs = _container(json)['Hub'] as List<Object?>? ?? const [];
    return [
      for (final hub in hubs.whereType<Map<String, Object?>>())
        if (types.contains(_typeOf(hub['type'] as String?)))
          ..._itemsOf(hub, server),
    ];
  }

  @override
  Future<List<MediaItem>> seasons(MediaServer server, String seriesId) async {
    final json = await _get('/library/metadata/$seriesId/children', server);
    final items = _itemsOf(json, server);
    items.sort((a, b) => (a.seasonNumber ?? 0).compareTo(b.seasonNumber ?? 0));
    return items;
  }

  @override
  Future<List<MediaItem>> episodes(
    MediaServer server,
    String seriesId, {
    String? seasonId,
  }) async {
    final parent = seasonId ?? seriesId;
    final json = await _get('/library/metadata/$parent/children', server);
    final items = _itemsOf(json, server);
    if (seasonId == null) {
      // A series answers seasons; each one then has to be walked for episodes.
      final out = <MediaItem>[];
      for (final season in items) {
        out.addAll(await episodes(server, seriesId, seasonId: season.id));
      }
      out.sort(_byEpisode);
      return out;
    }
    items.sort(_byEpisode);
    return items;
  }

  int _byEpisode(MediaItem a, MediaItem b) {
    final s = (a.seasonNumber ?? 0).compareTo(b.seasonNumber ?? 0);
    return s != 0 ? s : (a.episodeNumber ?? 0).compareTo(b.episodeNumber ?? 0);
  }

  /// The channels a Plex DVR is tuned to.
  ///
  /// Unlike Jellyfin, Plex does not answer channels off a single endpoint: the
  /// account's DVRs are listed first and each one then names its own channels,
  /// keyed by a path rather than a rating key. A server with no tuner answers no
  /// DVRs, which is an empty list and not an error.
  @override
  Future<List<MediaItem>> liveChannels(
    MediaServer server, {
    int limit = 200,
  }) async {
    final dvrs = _container(await _get('/livetv/dvrs', server))['Dvr'];
    final out = <MediaItem>[];
    for (final dvr in (dvrs as List<Object?>? ?? const [])) {
      if (dvr is! Map) continue;
      final dvrKey = (dvr['key'] ?? dvr['uuid'] ?? '').toString();
      if (dvrKey.isEmpty) continue;
      final json = await _get(
        '/livetv/dvrs/${Uri.encodeComponent(dvrKey)}/channels',
        server,
      );
      final channels = _container(json)['Channel'];
      for (final channel in (channels as List<Object?>? ?? const [])) {
        if (channel is! Map) continue;
        final item = _liveChannelOf(channel);
        if (item != null) out.add(item);
        if (out.length >= limit) return out;
      }
    }
    return out;
  }

  /// What is on now across those channels, as the guide knows it.
  ///
  /// A DVR answers its own airings under `all`, which is the channel's own
  /// programme list; that is the one place a Plex server says what is on.
  @override
  Future<List<MediaItem>> livePrograms(
    MediaServer server, {
    int limit = 200,
  }) async {
    final dvrs = _container(await _get('/livetv/dvrs', server))['Dvr'];
    final out = <MediaItem>[];
    for (final dvr in (dvrs as List<Object?>? ?? const [])) {
      if (dvr is! Map) continue;
      final dvrKey = (dvr['key'] ?? dvr['uuid'] ?? '').toString();
      if (dvrKey.isEmpty) continue;
      final json = await _get(
        '/livetv/dvrs/${Uri.encodeComponent(dvrKey)}/channels',
        server,
      );
      final channels = _container(json)['Channel'];
      for (final channel in (channels as List<Object?>? ?? const [])) {
        if (channel is! Map) continue;
        final key = (channel['key'] ?? '').toString();
        if (key.isEmpty) continue;
        try {
          final airings = _container(await _get('$key/all', server))['Video'];
          for (final airing in (airings as List<Object?>? ?? const [])) {
            if (airing is! Map) continue;
            out.add(_itemOf(Map<String, Object?>.from(airing), server.name));
            if (out.length >= limit) return out;
          }
        } on MediaServerException {
          // A channel without guide data answers nothing; the rest still count.
        }
      }
    }
    return out;
  }

  /// One channel row: its tune path is the id, so playing it is a `tune`.
  MediaItem? _liveChannelOf(Map channel) {
    final key = (channel['key'] ?? '').toString();
    final title = (channel['title'] ?? channel['callSign'] ?? '').toString();
    if (key.isEmpty || title.isEmpty) return null;
    final number =
        (channel['channelNumber'] ?? channel['vcn'] ?? channel['index'])
            ?.toString();
    final thumb = (channel['thumb'] ?? '').toString();
    return MediaItem(
      id: key,
      name: number == null || number.isEmpty ? title : '$number · $title',
      type: 'Video',
      imageTag: thumb.isEmpty ? null : thumb,
    );
  }

  @override
  Future<PlaybackTarget> playbackTarget(
    MediaServer server,
    String itemId, {
    Duration? startAt,
  }) async {
    if (itemId.startsWith('/livetv/')) return _tune(server, itemId);
    final json = await _get('/library/metadata/$itemId', server);
    final items = _itemsOfRaw(json);
    final raw = items.isEmpty ? const <String, Object?>{} : items.first;
    final part = _firstPart(raw);
    final key = part?['key'] as String?;
    if (key == null || key.isEmpty) {
      throw const MediaServerException(
        "Plex answered, but there is no file behind that title.",
      );
    }
    final protocol = (part?['protocol'] as String?) ?? '';
    final headers = {
      'X-Plex-Token': server.token,
      'X-Plex-Client-Identifier': deviceId,
      'X-Plex-Product': product,
    };
    if (protocol == 'hls') {
      return PlaybackTarget(
        url: _uri('/video/:/transcode/universal/start.m3u8', {
          'path': key,
          'mediaIndex': '0',
          'partIndex': '0',
          'protocol': 'hls',
          'directPlay': '0',
          'directStream': '1',
          'X-Plex-Token': server.token,
          if (startAt != null) 'offset': '${startAt.inSeconds}',
        }).toString(),
        headers: headers,
        hls: true,
      );
    }
    final resume = startAt ?? Duration.zero;
    return PlaybackTarget(
      url: _uri(key, {
        'X-Plex-Token': server.token,
        if (resume > Duration.zero) 'X-Plex-Client-Profile-Extra': '',
        if (resume > Duration.zero) 'offset': '${resume.inSeconds}',
      }).toString(),
      headers: headers,
      hls: false,
    );
  }

  /// Starts a live session on a channel and plays the session it opens.
  ///
  /// A channel has nothing to seek and no file of its own: the server tunes the
  /// tuner and answers with a session whose `Media/Part` key is the stream. The
  /// key is absolute, so it is played as it came — prefixed by the server it
  /// came from — rather than rebuilt from a library path.
  Future<PlaybackTarget> _tune(MediaServer server, String channelKey) async {
    final response = await _http
        .put(
          _uri('$channelKey/tune', {'X-Plex-Token': server.token}),
          headers: _headers(server.token),
        )
        .timeout(_timeout);
    final json = _decode(response);
    final items = _itemsOfRaw(json);
    final part = items.isEmpty ? null : _firstPart(items.first);
    final key = part?['key'] as String?;
    if (key == null || key.isEmpty) {
      throw const MediaServerException(
        "Plex tuned the channel but gave no stream back. The tuner may be busy.",
      );
    }
    final headers = {
      'X-Plex-Token': server.token,
      'X-Plex-Client-Identifier': deviceId,
      'X-Plex-Product': product,
    };
    return PlaybackTarget(
      url: key.startsWith('http')
          ? key
          : _uri(key, {'X-Plex-Token': server.token}).toString(),
      headers: headers,
      hls: key.contains('.m3u8') || key.contains('hls'),
    );
  }

  Map<String, Object?>? _firstPart(Map<String, Object?> item) {
    final media = item['Media'];
    if (media is! List || media.isEmpty) return null;
    final first = media.first;
    if (first is! Map) return null;
    final parts = first['Part'];
    if (parts is! List || parts.isEmpty) return null;
    final part = parts.first;
    return part is Map ? Map<String, Object?>.from(part) : null;
  }

  @override
  /// An item's picture, through Plex's own image resizer.
  ///
  /// A library item is a rating key and its thumb sits under it; a live channel
  /// is already a path, and its thumb hangs off the same path.
  Uri imageUrl(String itemId, {int width = 400}) {
    final thumb = itemId.startsWith('/')
        ? '$itemId/thumb'
        : '/library/metadata/$itemId/thumb';
    return Uri.parse(
      '${_clean(serverUrl)}/photo/:/transcode?width=$width&height='
      '${(width * 1.5).round()}&minSize=1&upscale=0&url='
      '${Uri.encodeQueryComponent(thumb)}',
    );
  }

  @override
  Map<String, String> imageHeaders(MediaServer server) => {
    'X-Plex-Token': server.token,
    'X-Plex-Client-Identifier': deviceId,
  };

  @override
  Future<void> setPlayed(MediaServer server, String itemId, bool played) async {
    await _send(server, played ? '/:/scrobble' : '/:/unscrobble', {
      'key': itemId,
      'identifier': 'com.plexapp.plugins.library',
    });
  }

  @override
  Future<void> reportPlayback(
    MediaServer server,
    String itemId, {
    required PlaybackReport report,
    Duration position = Duration.zero,
    String? mediaSourceId,
  }) async {
    if (report == PlaybackReport.stopped) {
      await _send(server, '/:/scrobble', {
        'key': itemId,
        'identifier': 'com.plexapp.plugins.library',
      });
      return;
    }
    final state = report == PlaybackReport.paused ? 'paused' : 'playing';
    await _send(server, '/:/timeline', {
      'ratingKey': itemId,
      'key': '/library/metadata/$itemId',
      'state': state,
      'time': '${position.inMilliseconds}',
      'duration': '0',
      'identifier': 'com.plexapp.plugins.library',
    });
  }

  @override
  void close() => _http.close();

  // ── transport ─────────────────────────────────────────────────────────────

  Future<Map<String, Object?>> _get(
    String path,
    MediaServer server, [
    Map<String, String>? query,
  ]) async {
    final response = await _http
        .get(_uri(path, query), headers: _headers(server.token))
        .timeout(_timeout);
    return _decode(response);
  }

  Future<void> _send(
    MediaServer server,
    String path,
    Map<String, String> query,
  ) async {
    final response = await _http
        .get(_uri(path, query), headers: _headers(server.token))
        .timeout(_timeout);
    if (response.statusCode >= 400) _decode(response);
  }

  Future<Map<String, Object?>> _plexTvJson(
    String method,
    String path, {
    String? bearer,
  }) async {
    final uri = Uri.parse('$_plexTv$path');
    final response = method == 'POST'
        ? await _http.post(uri, headers: _headers(bearer)).timeout(_timeout)
        : await _http.get(uri, headers: _headers(bearer)).timeout(_timeout);
    return _decode(response);
  }

  Map<String, Object?> _decode(http.Response response) {
    if (response.statusCode == 401 || response.statusCode == 403) {
      throw const MediaServerException(
        'Plex refused the sign-in. Sign in again.',
        statusCode: 401,
      );
    }
    if (response.statusCode >= 400) {
      throw MediaServerException(
        'Plex answered ${response.statusCode}.',
        statusCode: response.statusCode,
      );
    }
    final body = response.body.trim();
    if (body.isEmpty) return const {};
    try {
      final decoded = jsonDecode(body);
      return decoded is Map<String, Object?> ? decoded : const {};
    } on FormatException {
      throw const MediaServerException(
        "That address answered, but it isn't a Plex server.",
      );
    }
  }

  Map<String, Object?> _container(Map<String, Object?> json) {
    final container = json['MediaContainer'];
    return container is Map<String, Object?>
        ? container
        : const <String, Object?>{};
  }

  String _typeOf(String? type) => switch (type) {
    'movie' => 'Movie',
    'show' => 'Series',
    'season' => 'Season',
    'episode' => 'Episode',
    _ => 'Video',
  };

  List<Map<String, Object?>> _itemsOfRaw(Map<String, Object?> json) {
    final raw = _container(json)['Metadata'];
    return [
      for (final m in (raw as List<Object?>? ?? const []))
        if (m is Map) Map<String, Object?>.from(m),
    ];
  }

  List<MediaItem> _itemsOf(Map<String, Object?> json, MediaServer server) {
    final title = server.name;
    return [for (final raw in _itemsOfRaw(json)) _itemOf(raw, title)];
  }

  MediaItem _itemOf(Map<String, Object?> raw, String libraryTitle) {
    final type = _typeOf(raw['type'] as String?);
    final offset = (raw['viewOffset'] as num?)?.toInt() ?? 0;
    final durationMs = (raw['duration'] as num?)?.toInt() ?? 0;
    return MediaItem(
      id: (raw['ratingKey'] ?? '').toString(),
      name:
          (raw['title'] as String?) ??
          (raw['grandparentTitle'] as String?) ??
          '',
      type: type,
      seriesId: (raw['grandparentRatingKey'] ?? raw['parentRatingKey'])
          ?.toString(),
      seriesName: raw['grandparentTitle'] as String?,
      seasonId: (raw['parentRatingKey'])?.toString(),
      seasonNumber: (raw['parentIndex'] as num?)?.toInt(),
      episodeNumber: (raw['index'] as num?)?.toInt(),
      year: (raw['year'] as num?)?.toInt(),
      overview: raw['summary'] as String?,
      runTime: durationMs > 0 ? Duration(milliseconds: durationMs) : null,
      imageTag: raw['thumb'] as String?,
      backdropTag: raw['art'] as String?,
      played:
          (raw['viewCount'] as num?)?.toInt() != null &&
          (raw['viewCount'] as num?)!.toInt() > 0,
      resumePosition: offset > 0 ? Duration(milliseconds: offset) : null,
    );
  }
}

/// A PIN sign-in in progress.
class PlexPin {
  const PlexPin({required this.id, required this.code, required this.link});

  final int id;
  final String code;
  final Uri link;
}

/// One of the account's servers, with the connection this app will use.
class PlexServerRef {
  const PlexServerRef({
    required this.name,
    required this.clientIdentifier,
    required this.url,
    this.owned = false,
  });

  final String name;
  final String clientIdentifier;
  final String url;
  final bool owned;

  String get token => clientIdentifier;

  /// Reads `/api/v2/resources`. Local connections win over relay, because a
  /// relay is a hop through plex.tv and the slowest of the three.
  static List<PlexServerRef> listOf(Map<String, Object?> json) {
    final out = <PlexServerRef>[];
    for (final raw in (json['resources'] as List<Object?>? ?? const [])) {
      if (raw is! Map) continue;
      final provides = (raw['provides'] as String?) ?? '';
      if (!provides.split(',').contains('server')) continue;
      final connections = (raw['connections'] as List<Object?>? ?? const [])
          .whereType<Map>()
          .toList();
      if (connections.isEmpty) continue;
      final best = [...connections]
        ..sort((a, b) => _score(a).compareTo(_score(b)));
      final uri = (best.first['uri'] as String?) ?? '';
      if (uri.isEmpty) continue;
      out.add(
        PlexServerRef(
          name: (raw['name'] as String?) ?? 'Plex',
          clientIdentifier: (raw['clientIdentifier'] as String?) ?? '',
          url: uri.trim().replaceAll(RegExp(r'/+$'), ''),
          owned: raw['owned'] == true,
        ),
      );
    }
    return out;
  }

  static int _score(Map<Object?, Object?> connection) {
    if (connection['relay'] == true) return 3;
    if (connection['local'] == true) return 0;
    return 2;
  }
}
