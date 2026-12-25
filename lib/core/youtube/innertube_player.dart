import 'dart:convert';

import 'package:http/http.dart' as http;

import 'yt_hls.dart';

/// Resolves a YouTube video id to stream URLs by asking innertube's `/player`
/// directly, with the client identities a real YouTube app uses.
///
/// This exists because `youtube_explode_dart` cannot carry a trailer on its
/// own. Two things in its path fail on ordinary videos:
///
///  * It reads the watch page first and gives up when that page is not
///    playable — which is what a signed-out, cookie-less request gets for most
///    videos ("Sign in to confirm you're not a bot"). That verdict is reached
///    once, for the watch page, and then applied to every client.
///  * Its stream picker wants a *muxed* progressive file. The clients that do
///    answer serve adaptive-only formats, so the muxed list comes back empty
///    and the trailer is reported unavailable even though playable URLs were
///    sitting in the response.
///
/// The ladder below is ported from Flow's Android client
/// (Flow-Tube/Flow, `innertube/models/YouTubeClient.kt` and
/// `player/stream/InnerTubeVideoStreamExtractor.kt`): the same client names,
/// versions, device fields and user agents, tried in the same order, with the
/// per-client timeout and the visitor-data echo it relies on. visionOS leads
/// because it hands out direct URLs with no signature cipher and no `n`
/// parameter — the only kind this app can play without a JavaScript nsig
/// solver.
///
/// What is *not* ported: PO tokens and SABR. Both need a WebView running
/// BotGuard/DroidGuard, which a Flutter app has no business starting for a
/// 30-second trailer. Without them the visitor data is the only attestation we
/// can offer, so the ladder accepts the reality that some videos stay walled —
/// but the caller now gets a real reason instead of a generic failure, and can
/// fall back to another video (see `TrailerService`'s search fallback).
class InnertubePlayer {
  InnertubePlayer({http.Client? client}) : _http = client ?? http.Client();

  final http.Client _http;

  /// Short-lived memo so tapping "Watch trailer" right after the hero resolved
  /// does not ask YouTube a second time. Stream URLs are good for hours, so
  /// two minutes is conservative.
  final Map<String, _CachedMedia> _cache = {};

  /// How long one client gets before the ladder moves on. A walled client
  /// answers in a few hundred milliseconds; a slow one is not worth the wait
  /// when four more are queued behind it.
  static const Duration perClientTimeout = Duration(seconds: 6);

  /// How long one URL probe gets. A refusal is answered immediately; this only
  /// bounds a dead connection.
  static const Duration probeTimeout = Duration(seconds: 5);

  String? _visitorData;

  /// Resolves [videoId] to playable URLs, or null when every client refused.
  ///
  /// The ladder is tried in order and the first client that returns usable
  /// direct URLs wins. A refusal that means "this video is gone" stops the
  /// ladder early — a different client cannot bring a deleted video back, and
  /// the caller should look for a different video instead.
  Future<YouTubeMedia?> resolve(String videoId) async {
    if (videoId.isEmpty) return null;
    final cached = _cache[videoId];
    if (cached != null && !cached.isStale) return cached.media;

    for (final client in streamClients) {
      final media = await _ask(videoId, client);
      if (media != null && await _servesMedia(media, client)) {
        _cache[videoId] = _CachedMedia(media);
        return media;
      }
      if (_gone.contains(videoId)) return null;
    }
    // A walled visitor is often walled for every client. Re-rolling the
    // identity once and walking the ladder again is cheap next to giving up on
    // a trailer the user is waiting for.
    _visitorData = null;
    for (final client in streamClients) {
      final media = await _ask(videoId, client);
      if (media != null && await _servesMedia(media, client)) {
        _cache[videoId] = _CachedMedia(media);
        return media;
      }
      if (_gone.contains(videoId)) return null;
    }
    return null;
  }

  /// Where one client's media is handed on only after a byte of it came back.
  ///
  /// A `/player` response is not a promise: the URLs it carries are refused
  /// with a 403 when the identity that asked for them is not the one YouTube
  /// is willing to serve, and no amount of retrying the *player* changes that.
  /// Opening such a URL gives the player a file that never loads, which reads
  /// to the user as "trailer unavailable" a few seconds later. Probing costs
  /// one round trip and turns that into a fast fallback to the next client.
  Future<bool> _servesMedia(YouTubeMedia media, InnertubeClient client) async {
    final hls = media.hlsUrl;
    if (hls != null) {
      // The master playlist proves the visitor is allowed to stream this video,
      // and it is the URL the player will actually be given.
      return _isPlaylist(await _fetch(hls, userAgent: client.userAgent));
    }
    final track = media.bestVideo(hd: false) ?? media.bestMuxed;
    if (track == null) return false;
    return serves(track.url, userAgent: client.userAgent);
  }

  /// Narrows [masterUrl] to one rendition playlist at most [maxHeight] tall.
  ///
  /// Handing a player the master makes it probe every rendition before it shows
  /// a frame; a single variant starts straight away. Returns null when the
  /// playlist cannot be read, so the caller can fall back to a raw format.
  Future<String?> narrowHls(
    String masterUrl, {
    required int maxHeight,
    String? userAgent,
  }) async {
    final master = await _fetch(masterUrl, userAgent: userAgent);
    if (master == null || !_isPlaylist(master)) return null;
    final variants = YtHls.variants(master, Uri.parse(masterUrl));
    final chosen = YtHls.pick(variants, maxHeight: maxHeight);
    if (chosen == null) return null;
    if (!_isPlaylist(await _fetch(chosen.url, userAgent: userAgent))) return null;
    return chosen.url;
  }

  Future<String?> _fetch(String url, {String? userAgent}) async {
    try {
      final response = await _http
          .get(
            Uri.parse(url),
            headers: {
              if (userAgent != null && userAgent.isNotEmpty)
                'user-agent': userAgent,
            },
          )
          .timeout(probeTimeout);
      if (response.statusCode != 200) return null;
      return response.body;
    } catch (_) {
      return null;
    }
  }

  static bool _isPlaylist(String? body) =>
      body != null && body.startsWith('#EXTM3U');

  /// Whether [url] is actually being served. A ranged request is enough: it is
  /// the same authorisation check a full download answers, at a few kilobytes.
  Future<bool> serves(String url, {String? userAgent}) async {
    if (url.isEmpty) return false;
    try {
      final response = await _http
          .get(
            Uri.parse(url),
            headers: {
              'range': 'bytes=0-2047',
              if (userAgent != null && userAgent.isNotEmpty)
                'user-agent': userAgent,
            },
          )
          .timeout(probeTimeout);
      return response.statusCode == 200 || response.statusCode == 206;
    } catch (_) {
      return false;
    }
  }

  /// The User-Agent of the client named [client], when it is still on the
  /// ladder. googlevideo binds a stream URL to the identity that requested it,
  /// so a player opening one without that header can be refused.
  static String? userAgentFor(String client) {
    for (final candidate in streamClients) {
      if (candidate.name == client) return candidate.userAgent;
    }
    return null;
  }

  /// The video is gone (deleted, private, blocked) rather than temporarily
  /// refused — the caller should stop trying this id.
  bool isGone(String videoId) => _gone.contains(videoId);
  final Set<String> _gone = {};

  void dispose() {
    _cache.clear();
    _http.close();
  }

  Future<YouTubeMedia?> _ask(String videoId, InnertubeClient client) async {
    try {
      final response = await _post(
        client,
        {'videoId': videoId, 'contentCheckOk': true, 'racyCheckOk': true},
      ).timeout(perClientTimeout);
      final media = YouTubeMedia.parse(response, client: client.name);
      if (media != null) return media;
      if (YouTubeMedia.isGoneResponse(response)) _gone.add(videoId);
      return null;
    } catch (_) {
      return null;
    }
  }

  Future<Map<String, dynamic>> _post(
    InnertubeClient client,
    Map<String, dynamic> payload,
  ) async {
    final visitor = await _visitor(client);
    final response = await _http.post(
      Uri.parse('https://www.youtube.com/youtubei/v1/player?prettyPrint=false'),
      headers: {
        'content-type': 'application/json',
        'user-agent': client.userAgent,
        'x-youtube-client-name': client.number,
        'x-youtube-client-version': client.version,
        'x-goog-visitor-id': visitor,
        'origin': 'https://www.youtube.com',
        'referer': 'https://www.youtube.com/',
        'cookie': 'CONSENT=YES+cb',
      },
      body: jsonEncode({
        'context': {
          'client': {
            ...client.context,
            'visitorData': visitor,
            'hl': 'en',
            'gl': 'US',
          },
        },
        ...payload,
      }),
    );
    if (response.statusCode != 200) {
      throw StateError('player HTTP ${response.statusCode}');
    }
    return jsonDecode(response.body) as Map<String, dynamic>;
  }

  /// Visitor data is the one attestation available without a PO token, and it
  /// is not optional: without it every client answers LOGIN_REQUIRED. Read
  /// once per process (and again after a re-roll) from `sw.js_data`, which is
  /// the same place `youtube_explode_dart` takes it from.
  Future<String> _visitor(InnertubeClient client) async {
    final cached = _visitorData;
    if (cached != null) return cached;
    final response = await _http.get(
      Uri.parse('https://www.youtube.com/sw.js_data'),
      headers: {
        'user-agent': client.userAgent,
        'content-type': 'application/json',
        'cookie': 'CONSENT=YES+cb',
      },
    );
    if (response.statusCode != 200) {
      throw StateError('visitor bootstrap HTTP ${response.statusCode}');
    }
    var body = response.body;
    if (body.startsWith(")]}'")) body = body.substring(4);
    final parsed = jsonDecode(body);
    final visitor = _deepVisitor(parsed);
    if (visitor == null || visitor.isEmpty) {
      throw StateError('visitor bootstrap: no visitorData');
    }
    return _visitorData = visitor;
  }

  /// `sw.js_data` is a nested array whose shape Google has changed before, so
  /// the visitor string is found by shape — a long protobuf-ish token that
  /// starts with `Cg` — rather than by index.
  static String? _deepVisitor(Object? node) {
    if (node is List) {
      for (final entry in node) {
        final found = _deepVisitor(entry);
        if (found != null) return found;
      }
      return null;
    }
    if (node is String && node.length > 20 && node.startsWith('Cg')) return node;
    return null;
  }
}

class _CachedMedia {
  _CachedMedia(this.media) : _at = DateTime.now();
  final YouTubeMedia media;
  final DateTime _at;
  bool get isStale => DateTime.now().difference(_at) > const Duration(minutes: 2);
}

/// A device identity YouTube binds stream URLs to.
class InnertubeClient {
  const InnertubeClient({
    required this.name,
    required this.version,
    required this.number,
    required this.userAgent,
    this.osName,
    this.osVersion,
    this.deviceMake,
    this.deviceModel,
    this.androidSdkVersion,
  });

  final String name;
  final String version;

  /// The `X-Youtube-Client-Name` number. Sent as a string, like the header.
  final String number;
  final String userAgent;
  final String? osName;
  final String? osVersion;
  final String? deviceMake;
  final String? deviceModel;
  final String? androidSdkVersion;

  Map<String, dynamic> get context => {
    'clientName': name,
    'clientVersion': version,
    'userAgent': userAgent,
    if (osName != null) 'osName': osName,
    if (osVersion != null) 'osVersion': osVersion,
    if (deviceMake != null) 'deviceMake': deviceMake,
    if (deviceModel != null) 'deviceModel': deviceModel,
    if (androidSdkVersion != null) 'androidSdkVersion': androidSdkVersion,
  };
}

/// The ladder. Order matters: it is Flow's, and it is ordered by what answers
/// anonymously with direct URLs rather than by device popularity.
const List<InnertubeClient> streamClients = [
  // Direct URLs, no cipher, no `n` — the cheapest path to a first frame.
  InnertubeClient(
    name: 'VISIONOS',
    version: '1.02',
    number: '101',
    userAgent:
        'Mozilla/5.0 (Macintosh; Intel Mac OS X 15_7_3) AppleWebKit/605.1.15 '
        '(KHTML, like Gecko) Version/26.0 Safari/605.1.15',
    osName: 'visionOS',
    osVersion: '26.5.23O471',
    deviceMake: 'Apple',
    deviceModel: 'RealityDevice17,1',
  ),
  // The other Apple client. When visionOS is walled this one is frequently
  // not, and its adaptive formats are still direct.
  InnertubeClient(
    name: 'IOS',
    version: '21.03.1',
    number: '5',
    userAgent:
        'com.google.ios.youtube/21.03.1 (iPhone16,2; U; CPU iOS 18_2 like Mac OS X;)',
    osVersion: '18.2.22C152',
    deviceMake: 'Apple',
    deviceModel: 'iPhone16,2',
  ),
  InnertubeClient(
    name: 'ANDROID_VR',
    version: '1.61.48',
    number: '28',
    userAgent:
        'com.google.android.apps.youtube.vr.oculus/1.61.48 '
        '(Linux; U; Android 12; en_US; Oculus Quest 3; Build/SQ3A.220605.009.A1; '
        'Cronet/132.0.6808.3)',
    osName: 'Android',
    osVersion: '12',
    deviceMake: 'Oculus',
    deviceModel: 'Quest 3',
    androidSdkVersion: '32',
  ),
  // The PlayStation embed. Anonymous by design (login is optional), which is
  // exactly the property worth having after the app clients have refused.
  InnertubeClient(
    name: 'TVHTML5_SIMPLY_EMBEDDED_PLAYER',
    version: '2.0',
    number: '85',
    userAgent:
        'Mozilla/5.0 (PlayStation; PlayStation 4/12.02) AppleWebKit/605.1.15 '
        '(KHTML, like Gecko) Version/15.4 Safari/605.1.15',
  ),
  // Samsung's Tizen TV app. Flow measured it serving past the wall that stops
  // the app clients, at the cost of signed formats — kept last, because those
  // need the signature timestamp and this app would rather not.
  InnertubeClient(
    name: 'TVHTML5',
    version: '5.20260707',
    number: '7',
    userAgent:
        'Mozilla/5.0 (SMART-TV; Linux; Tizen 2.4.0) AppleWebKit/538.1 '
        '(KHTML, like Gecko) Version/2.4.0 TV Safari/538.1',
    osName: 'Tizen',
    osVersion: '2.4.0',
    deviceMake: 'Samsung',
    deviceModel: 'SmartTV',
  ),
];

/// One stream inside a player response.
class YouTubeFormat {
  const YouTubeFormat({
    required this.itag,
    required this.url,
    required this.mimeType,
    this.height,
    this.bitrate = 0,
    this.contentLength,
  });

  final int itag;
  final String url;
  final String mimeType;
  final int? height;
  final int bitrate;
  final int? contentLength;

  bool get isVideo => mimeType.startsWith('video/');
  bool get isAudio => mimeType.startsWith('audio/');

  /// H.264 in MP4 is what the player decodes in hardware on every device this
  /// app ships to. VP9/AV1 also play, but they are picked only when nothing
  /// else is on offer, so a phone that would stutter on AV1 does not.
  bool get isH264 => mimeType.contains('avc1');
  bool get isM4a => mimeType.contains('mp4a');

  static YouTubeFormat? fromJson(Object? node) {
    if (node is! Map) return null;
    final url = node['url'];
    // Ciphered formats are not playable here: deciphering needs the player
    // script and an nsig solver. They are dropped rather than guessed at, so
    // a client that serves only those loses the ladder step it was given.
    if (url is! String || url.isEmpty) return null;
    final mime = node['mimeType'];
    if (mime is! String) return null;
    return YouTubeFormat(
      itag: int.tryParse('${node['itag'] ?? ''}') ?? 0,
      url: url,
      mimeType: mime,
      height: int.tryParse('${node['height'] ?? ''}'),
      bitrate: int.tryParse('${node['bitrate'] ?? ''}') ?? 0,
      contentLength: int.tryParse('${node['contentLength'] ?? ''}'),
    );
  }
}

/// A video's playable formats, as served by one client.
class YouTubeMedia {
  const YouTubeMedia({
    required this.video,
    required this.audio,
    required this.muxed,
    required this.client,
    this.hlsUrl,
    this.title,
    this.author,
  });

  /// Adaptive video-only, best first.
  final List<YouTubeFormat> video;
  final List<YouTubeFormat> audio;

  /// Progressive (video+audio in one file), best first. Usually empty for the
  /// clients on [streamClients] — YouTube stopped serving muxed files to them.
  final List<YouTubeFormat> muxed;

  /// The HLS master playlist, when the client served one. This is the only
  /// shape of stream YouTube actually hands out to a request without a PO
  /// token: the per-format URLs beside it are refused with an empty 403.
  final String? hlsUrl;
  final String client;
  final String? title;
  final String? author;

  bool get isEmpty => video.isEmpty && muxed.isEmpty && hlsUrl == null;

  /// The video track to play: [hd] caps at 1080p, otherwise the lightest
  /// sensible one (the hero banner is cover-fitted, so resolution is wasted
  /// there).
  YouTubeFormat? bestVideo({required bool hd}) {
    if (video.isEmpty) return muxed.isNotEmpty ? muxed.first : null;
    final h264 = video.where((f) => f.isH264).toList();
    // Fall back to whatever is there rather than refusing to play AV1/VP9.
    final pool = h264.isEmpty ? video : h264;
    final sorted = [...pool]
      ..sort((a, b) => (b.height ?? 0).compareTo(a.height ?? 0));
    if (hd) {
      final capped = sorted.where((f) => (f.height ?? 0) <= 1080);
      return capped.isNotEmpty ? capped.first : sorted.last;
    }
    final capped = sorted.where((f) => (f.height ?? 0) <= 480).toList();
    return capped.isNotEmpty ? capped.first : sorted.last;
  }

  /// The audio track to attach to [bestVideo]. Prefers m4a: it is the codec
  /// every container/decoder pair in the app already handles.
  YouTubeFormat? bestAudio() {
    if (audio.isEmpty) return null;
    final m4a = audio.where((f) => f.isM4a).toList();
    final pool = m4a.isEmpty ? audio : m4a;
    return (pool.toList()..sort((a, b) => b.bitrate.compareTo(a.bitrate))).first;
  }

  /// The muxed file, when the response has one — what a download wants.
  YouTubeFormat? get bestMuxed {
    if (muxed.isEmpty) return null;
    final h264 = muxed.where((f) => f.isH264).toList();
    final pool = h264.isEmpty ? muxed : h264;
    return (pool.toList()..sort((a, b) => (b.height ?? 0).compareTo(a.height ?? 0)))
        .first;
  }

  /// Parses one `/player` response. Public so the node shapes stay testable
  /// against a captured response. Returns null when the response carries no
  /// usable direct URLs — a refusal, a walled visitor, or ciphered-only
  /// formats all land here as "this client did not work".
  static YouTubeMedia? parse(Map<String, dynamic> data, {required String client}) {
    final status = _status(data);
    if (status != 'OK') return null;
    final streaming = data['streamingData'];
    if (streaming is! Map) return null;
    final video = <YouTubeFormat>[];
    final audio = <YouTubeFormat>[];
    final muxed = <YouTubeFormat>[];
    for (final entry in (streaming['adaptiveFormats'] as List? ?? const [])) {
      final format = YouTubeFormat.fromJson(entry);
      if (format == null) continue;
      if (format.isVideo) video.add(format);
      if (format.isAudio) audio.add(format);
    }
    for (final entry in (streaming['formats'] as List? ?? const [])) {
      final format = YouTubeFormat.fromJson(entry);
      if (format != null && format.isVideo) muxed.add(format);
    }
    if (video.isEmpty && muxed.isEmpty && streaming['hlsManifestUrl'] is! String) {
      return null;
    }
    final details = data['videoDetails'];
    final hls = streaming['hlsManifestUrl'];
    return YouTubeMedia(
      video: video,
      audio: audio,
      muxed: muxed,
      hlsUrl: hls is String && hls.startsWith('https://') ? hls : null,
      client: client,
      title: details is Map ? details['title']?.toString() : null,
      author: details is Map ? details['author']?.toString() : null,
    );
  }

  /// True when the response says the video itself is unavailable, so trying
  /// another client is pointless and the caller should find another video.
  static bool isGoneResponse(Map<String, dynamic> data) {
    final status = _status(data);
    if (status == 'ERROR') return true;
    final reason = _reason(data).toLowerCase();
    return reason.contains('video unavailable') ||
        reason.contains('private video') ||
        reason.contains('removed by the uploader') ||
        reason.contains('does not exist');
  }

  static String _status(Map<String, dynamic> data) {
    final playability = data['playabilityStatus'];
    if (playability is! Map) return '';
    return playability['status']?.toString() ?? '';
  }

  static String _reason(Map<String, dynamic> data) {
    final playability = data['playabilityStatus'];
    if (playability is! Map) return '';
    final reason = playability['reason'];
    if (reason is String) return reason;
    return playability['errorScreen']?.toString() ?? '';
  }
}
