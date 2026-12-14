import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:youtube_explode_dart/youtube_explode_dart.dart' as yt;

import 'youtube_gateway.dart';

/// The gateway that talks to YouTube directly.
///
/// Search goes through innertube (`youtubei/v1/search`) instead of scraping the
/// results page. The page parser in `youtube_explode_dart` throws on layouts it
/// does not know — `gaming` and `news today` both die with a `NoSuchMethodError`
/// halfway through the list — and a search that throws takes the whole source
/// down with it. Innertube answers with plain JSON, so one unfamiliar renderer
/// costs one skipped item rather than the entire page.
///
/// Player and stream extraction stay with `youtube_explode_dart`: signature
/// deciphering, HLS manifests and muxed stream selection are a lot of machinery
/// to redo, and none of it is broken.
class InnertubeGateway implements YoutubeGateway {
  InnertubeGateway({http.Client? client}) : _http = client ?? http.Client();

  final http.Client _http;
  yt.YoutubeExplode? _explode;
  _Session? _session;
  final Map<String, _SearchCursor> _searches = {};

  yt.YoutubeExplode get _yt => _explode ??= yt.YoutubeExplode();

  static const _userAgent =
      'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 '
      '(KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36';

  Map<String, String> get _headers => const {
    'user-agent': _userAgent,
    'accept-language': 'en-US,en;q=0.9',
    'cookie': 'CONSENT=YES+cb',
  };

  @override
  Future<List<YoutubeVideoInfo>> search(String query, {int page = 1}) async {
    if (query.trim().isEmpty || page < 1) return const [];
    var cursor = _searches[query];
    if (cursor == null || page < cursor.page) {
      final first = await _searchPage({'query': query});
      cursor = _SearchCursor(first.items, first.token);
      _searches[query] = cursor;
    }
    while (cursor.page < page) {
      final token = cursor.token;
      if (token == null) {
        cursor.page = page;
        return const [];
      }
      final next = await _searchPage({'continuation': token});
      cursor
        ..items = next.items
        ..token = next.token
        ..page = cursor.page + 1;
    }
    return cursor.items;
  }

  @override
  Future<YoutubeVideoInfo?> video(String id) async {
    if (id.isEmpty) return null;
    try {
      return _info(await _yt.videos.get(id));
    } catch (_) {
      // Unavailable, private, region-locked, or the bot check. A missing video
      // is a normal outcome here, not an exception the UI should see.
      return null;
    }
  }

  @override
  Future<List<YoutubeRendition>> renditions(String id) async {
    if (id.isEmpty) return const [];
    try {
      final manifest = await _yt.videos.streamsClient.getManifest(id);
      return [
        // HLS first: it is the only rendition a live broadcast has, and for a
        // normal video it adapts instead of pinning one quality.
        for (final hls in manifest.hls)
          YoutubeRendition(url: hls.url.toString(), label: 'Auto', hls: true),
        // Progressive muxed files, best quality first. These cap at 720p but
        // are a single URL, which is what a download wants.
        for (final muxed in manifest.muxed.sortByVideoQuality().reversed)
          YoutubeRendition(
            url: muxed.url.toString(),
            label: muxed.qualityLabel,
          ),
      ];
    } catch (_) {
      return const [];
    }
  }

  @override
  void dispose() {
    _explode?.close();
    _explode = null;
    _session = null;
    _searches.clear();
    _http.close();
  }

  Future<({List<YoutubeVideoInfo> items, String? token})> _searchPage(
    Map<String, dynamic> payload,
  ) async => parseSearchResponse(await _post('search', payload));

  Future<Map<String, dynamic>> _post(
    String endpoint,
    Map<String, dynamic> payload,
  ) async {
    final session = await _sessionFor();
    final response = await _http.post(
      Uri.parse(
        'https://www.youtube.com/youtubei/v1/$endpoint'
        '?key=${session.apiKey}&prettyPrint=false',
      ),
      headers: {
        ..._headers,
        'content-type': 'application/json',
        'x-goog-visitor-id': session.visitorData,
        'x-youtube-client-name': '1',
        'x-youtube-client-version': session.clientVersion,
        'origin': 'https://www.youtube.com',
        'referer': 'https://www.youtube.com/',
      },
      body: jsonEncode({
        'context': {
          'client': {
            'clientName': 'WEB',
            'clientVersion': session.clientVersion,
            'hl': 'en',
            'gl': 'US',
            'visitorData': session.visitorData,
          },
        },
        ...payload,
      }),
    );
    if (response.statusCode != 200) {
      // A stale client version is rejected with a 400. Dropping the session
      // makes the next call bootstrap a fresh one instead of failing forever.
      _session = null;
      throw StateError('YouTube $endpoint failed: HTTP ${response.statusCode}');
    }
    return jsonDecode(response.body) as Map<String, dynamic>;
  }

  /// The visitor data, API key and client version come from the page YouTube
  /// serves: the innertube endpoints reject values the caller invents.
  Future<_Session> _sessionFor() async {
    final cached = _session;
    if (cached != null) return cached;
    final response = await _http.get(
      Uri.parse('https://www.youtube.com/'),
      headers: _headers,
    );
    if (response.statusCode != 200) {
      throw StateError('YouTube bootstrap failed: HTTP ${response.statusCode}');
    }
    final html = response.body;
    final visitor =
        _capture(html, r'"VISITOR_DATA":"([^"]+)"') ??
        _capture(html, r'"visitorData":"([^"]+)"');
    final key = _capture(html, r'"INNERTUBE_API_KEY":"([^"]+)"');
    final version = _capture(html, r'"INNERTUBE_CLIENT_VERSION":"([^"]+)"');
    if (visitor == null || key == null || version == null) {
      throw StateError('YouTube bootstrap failed: no client config');
    }
    return _session = _Session(
      visitorData: visitor,
      apiKey: key,
      clientVersion: version,
    );
  }

  static String? _capture(String source, String pattern) =>
      RegExp(pattern).firstMatch(source)?.group(1);

  /// Pulls the videos out of one innertube search response, plus the token for
  /// the next page. Public so the parser can be tested against a captured
  /// response without a network call.
  ///
  /// Every renderer that is not a `videoRenderer` (channel shelves, playlist
  /// rows, ads, "people also watched") is skipped by shape, so an unfamiliar
  /// node degrades to a missing item instead of an exception.
  static ({List<YoutubeVideoInfo> items, String? token}) parseSearchResponse(
    Map<String, dynamic> data,
  ) {
    final items = <YoutubeVideoInfo>[];
    final seen = <String>{};
    String? token;

    void walk(Object? node) {
      if (node is List) {
        for (final entry in node) {
          walk(entry);
        }
        return;
      }
      if (node is! Map) return;
      final video = node['videoRenderer'];
      if (video is Map) {
        final info = _fromVideoRenderer(video);
        if (info != null && seen.add(info.id)) items.add(info);
      }
      final continuation = node['continuationItemRenderer'];
      if (continuation is Map) {
        final next = _dig(continuation, const [
          'continuationEndpoint',
          'continuationCommand',
          'token',
        ]);
        if (next is String && next.isNotEmpty) token = next;
      }
      for (final value in node.values) {
        walk(value);
      }
    }

    walk(data);
    return (items: items, token: token);
  }

  static YoutubeVideoInfo? _fromVideoRenderer(Map<dynamic, dynamic> video) {
    final id = video['videoId'];
    if (id is! String || id.isEmpty) return null;
    final title = _text(video['title']);
    if (title == null) return null;
    final author =
        _text(video['ownerText']) ??
        _text(video['longBylineText']) ??
        _text(video['shortBylineText']) ??
        '';
    final thumbnails = _dig(video, const ['thumbnail', 'thumbnails']);
    String? thumbnail;
    if (thumbnails is List && thumbnails.isNotEmpty) {
      final last = thumbnails.last;
      if (last is Map && last['url'] is String) {
        thumbnail = last['url'] as String;
      }
    }
    return YoutubeVideoInfo(
      id: id,
      title: title,
      author: author,
      description: _text(video['descriptionSnippet']),
      duration: _duration(_text(video['lengthText'])),
      published: _relativeDate(_text(video['publishedTimeText'])),
      thumbnail: thumbnail ?? 'https://i.ytimg.com/vi/$id/hqdefault.jpg',
    );
  }

  /// Reads either a `simpleText` node or a `runs` list into one string.
  static String? _text(Object? node) {
    if (node is! Map) return null;
    final simple = node['simpleText'];
    if (simple is String && simple.trim().isNotEmpty) return simple.trim();
    final runs = node['runs'];
    if (runs is List) {
      final buffer = StringBuffer();
      for (final run in runs) {
        if (run is Map && run['text'] is String) buffer.write(run['text']);
      }
      final text = buffer.toString().trim();
      if (text.isNotEmpty) return text;
    }
    return null;
  }

  static Object? _dig(Object? node, List<String> path) {
    var current = node;
    for (final key in path) {
      if (current is! Map) return null;
      current = current[key];
    }
    return current;
  }

  /// "2:52:31", "56:51", "0:42" → duration. Live streams and unknown lengths
  /// have no `lengthText`, and come back as zero.
  static Duration _duration(String? text) {
    if (text == null) return Duration.zero;
    var seconds = 0;
    var digits = 0;
    for (final part in text.split(':')) {
      final value = int.tryParse(part.trim());
      if (value == null) return Duration.zero;
      seconds = seconds * 60 + value;
      digits++;
    }
    return digits == 0 ? Duration.zero : Duration(seconds: seconds);
  }

  static final _ago = RegExp(
    r'(\d+)\s+(second|minute|hour|day|week|month|year)',
  );

  /// "3 years ago" → a date, so a card can show a year. YouTube only ever
  /// gives a relative stamp here, so this is the closest it gets.
  static DateTime? _relativeDate(String? text) {
    if (text == null) return null;
    final match = _ago.firstMatch(text);
    final count = int.tryParse(match?.group(1) ?? '');
    if (match == null || count == null) return null;
    final now = DateTime.now();
    return switch (match.group(2)) {
      'second' => now.subtract(Duration(seconds: count)),
      'minute' => now.subtract(Duration(minutes: count)),
      'hour' => now.subtract(Duration(hours: count)),
      'day' => now.subtract(Duration(days: count)),
      'week' => now.subtract(Duration(days: 7 * count)),
      'month' => DateTime(now.year, now.month - count, now.day),
      _ => DateTime(now.year - count, now.month, now.day),
    };
  }

  static YoutubeVideoInfo _info(yt.Video video) => YoutubeVideoInfo(
    id: video.id.value,
    title: video.title,
    author: video.author,
    description: video.description,
    duration: video.duration,
    published: video.publishDate,
    thumbnail: video.thumbnails.highResUrl,
  );
}

/// What YouTube tells the page it must echo back on every innertube call.
class _Session {
  const _Session({
    required this.visitorData,
    required this.apiKey,
    required this.clientVersion,
  });

  final String visitorData;
  final String apiKey;
  final String clientVersion;
}

/// One query's search state: the page it currently holds, and how to reach the
/// next one.
class _SearchCursor {
  _SearchCursor(this.items, this.token);

  List<YoutubeVideoInfo> items;
  String? token;
  int page = 1;
}
