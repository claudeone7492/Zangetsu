import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';

import '../debrid/magnet_hash.dart';

/// One file inside a torrent TorrServer is serving.
class TorrServerFile {
  const TorrServerFile({
    required this.id,
    required this.path,
    required this.length,
  });

  final int id;
  final String path;
  final int length;

  static TorrServerFile? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final id = _int(raw['id']);
    if (id == null) return null;
    return TorrServerFile(
      id: id,
      path: '${raw['path'] ?? ''}',
      length: _int(raw['length']) ?? 0,
    );
  }
}

/// What TorrServer knows about one torrent: its title, how much of it is on
/// disk, how many peers, and which files it holds.
class TorrServerTorrent {
  const TorrServerTorrent({
    required this.hash,
    required this.title,
    required this.totalBytes,
    required this.preloadedBytes,
    required this.peers,
    required this.speedBps,
    required this.files,
  });

  final String hash;
  final String title;
  final int totalBytes;
  final int preloadedBytes;
  final int peers;
  final int speedBps;
  final List<TorrServerFile> files;

  /// 0…1. TorrServer streams while it downloads, so this is the share already
  /// on disk, not a gate on playing.
  double get progress => totalBytes <= 0
      ? 0
      : (preloadedBytes / totalBytes).clamp(0.0, 1.0).toDouble();

  /// The file a player should open: the largest one that looks like video, or
  /// the largest one at all when nothing is named like a film.
  int? get playableFileId {
    if (files.isEmpty) return null;
    var best = files.first;
    for (final f in files) {
      if (f.length > best.length) best = f;
    }
    for (final f in files) {
      if (_looksLikeVideo(f.path) && f.length >= best.length ~/ 4) return f.id;
    }
    return best.id;
  }

  static bool _looksLikeVideo(String path) {
    final p = path.toLowerCase();
    return p.endsWith('.mp4') ||
        p.endsWith('.mkv') ||
        p.endsWith('.webm') ||
        p.endsWith('.avi') ||
        p.endsWith('.mov') ||
        p.endsWith('.m4v');
  }

  /// Tolerant of the field names TorrServer has used across versions: the hash
  /// travels as `hash` or `torrent_hash`, the sizes under `stat`, and a file
  /// list as `file_stats`.
  static TorrServerTorrent? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final hash = '${raw['hash'] ?? raw['torrent_hash'] ?? ''}';
    if (hash.isEmpty) return null;
    final stat = raw['stat'] is Map ? raw['stat'] as Map : const {};
    final files = <TorrServerFile>[
      for (final f in _list(raw['file_stats'] ?? raw['files']))
        ?TorrServerFile.fromJson(f),
    ];
    return TorrServerTorrent(
      hash: hash,
      title: '${raw['title'] ?? ''}',
      totalBytes: _int(stat['torrent_size']) ?? _int(raw['size']) ?? 0,
      preloadedBytes:
          _int(stat['preloaded_bytes']) ?? _int(raw['preloaded_bytes']) ?? 0,
      peers: _int(stat['active_peers']) ?? _int(raw['peers']) ?? 0,
      speedBps: _int(stat['download_speed']) ?? _int(raw['speed']) ?? 0,
      files: files,
    );
  }
}

/// Speaks to a TorrServer instance — the same server VyseTV's torrent settings
/// talk to — so a phone can hand magnets to a box that stays awake, does the
/// downloading, and serves an HTTP stream this app's player opens.
///
/// The built-in engine is still the default: this is used only when a URL is
/// set in Settings › Torrents. The wire protocol is TorrServer's own, which is
/// one POST per action on `/torrents` (`add`, `get`, `rem`, `list`) plus
/// `/stream/{hash}/{index}` for the bytes, so a version that renames a field
/// degrades to "no peers yet" rather than a dead stream.
class TorrServerClient {
  TorrServerClient(this._dio, String baseUrl) : baseUrl = normalise(baseUrl);

  final Dio _dio;
  final String baseUrl;

  /// Accepts what people paste: `192.168.1.5:8090`, `http://box:8090/`,
  /// `https://…/torrserver`. A bare host gets `http://`, which is what a
  /// TorrServer on the LAN answers.
  static String normalise(String raw) {
    var v = raw.trim();
    if (v.isEmpty) return '';
    if (!v.contains('://')) v = 'http://$v';
    while (v.endsWith('/')) {
      v = v.substring(0, v.length - 1);
    }
    return v;
  }

  /// The server's version, or null when it is not answering. Doubles as the
  /// "test connection" probe, because `/echo` is the one endpoint every
  /// TorrServer build has.
  Future<String?> version() async {
    try {
      final res = await _dio.getUri<String>(
        Uri.parse('$baseUrl/echo'),
        options: Options(
          responseType: ResponseType.plain,
          validateStatus: (s) => s != null && s < 500,
          receiveTimeout: const Duration(seconds: 6),
        ),
      );
      if (res.statusCode != 200) return null;
      final body = (res.data ?? '').trim();
      return body.isEmpty ? '' : body;
    } catch (_) {
      return null;
    }
  }

  /// Hands [link] (a magnet, a hash, or a .torrent URL) over and answers with
  /// its hash. The hash is read from the magnet itself when it carries one, so
  /// a server that answers with plain text still gives us something to poll.
  Future<String> add(String link, {String title = ''}) async {
    final res = await _action({
      'action': 'add',
      'link': link,
      'save_to_db': true,
      if (title.isNotEmpty) 'title': title,
    });
    final fromResponse = _hashOf(res);
    if (fromResponse != null) return fromResponse;
    final fromLink = parseMagnetHash(link);
    if (fromLink != null) return fromLink;
    throw TorrServerException('The server did not answer with a torrent.');
  }

  /// The torrent's state, or null when the server does not know it (yet).
  Future<TorrServerTorrent?> get(String hash) async {
    try {
      final res = await _action({'action': 'get', 'hash': hash});
      return TorrServerTorrent.fromJson(res);
    } catch (_) {
      return null;
    }
  }

  Future<List<TorrServerTorrent>> list() async {
    try {
      final res = await _action({'action': 'list'});
      return [for (final t in _list(res)) ?TorrServerTorrent.fromJson(t)];
    } catch (_) {
      return const [];
    }
  }

  /// Stops serving [hash] and forgets it (`rem`), which is what a player does
  /// on close for a stream it started.
  Future<void> remove(String hash) async {
    try {
      await _action({'action': 'rem', 'hash': hash});
    } catch (_) {
      // A server that is already gone needs no goodbye.
    }
  }

  /// The URL a player opens for one file of a torrent.
  String streamUrl(String hash, {int fileIndex = 0}) =>
      '$baseUrl/stream/$hash/$fileIndex';

  /// Waits until the server has the torrent's file list, then answers with the
  /// stream URL of its playable file.
  ///
  /// TorrServer serves progressively — the player can start on the first pieces
  /// — so this waits for metadata, not for the whole download. [onProgress] is
  /// told the share already on disk so the player can say "Buffering 12%".
  Future<String> stream(
    String link, {
    void Function(double progress, int peers)? onProgress,
    Duration timeout = const Duration(seconds: 45),
    Duration poll = const Duration(seconds: 1),
  }) async {
    final hash = await add(link);
    final deadline = DateTime.now().add(timeout);
    while (DateTime.now().isBefore(deadline)) {
      final t = await get(hash);
      if (t != null) {
        onProgress?.call(t.progress, t.peers);
        final file = t.playableFileId;
        if (file != null) return streamUrl(hash, fileIndex: file);
      }
      await Future<void>.delayed(poll);
    }
    throw TorrServerException(
      'The server took the torrent but never listed a file to play.',
    );
  }

  Future<Object?> _action(Map<String, Object?> body) async {
    final res = await _dio.postUri<dynamic>(
      Uri.parse('$baseUrl/torrents'),
      data: body,
      options: Options(
        contentType: Headers.jsonContentType,
        responseType: ResponseType.plain,
        validateStatus: (s) => s != null && s < 500,
      ),
    );
    if (res.statusCode == null || res.statusCode! >= 400) {
      throw TorrServerException(
        'The server answered ${res.statusCode} to "${body['action']}".',
      );
    }
    final raw = res.data;
    if (raw is Map || raw is List) return raw;
    final text = '${raw ?? ''}'.trim();
    if (text.isEmpty) return null;
    // `add` answers with a bare hash on some builds and with JSON on others.
    try {
      return _decode(text);
    } catch (_) {
      return text;
    }
  }

  static Object? _decode(String text) {
    final t = text.trim();
    if (!t.startsWith('{') && !t.startsWith('[')) return t;
    return jsonDecode(t);
  }

  static String? _hashOf(Object? res) {
    if (res is Map) {
      final h = '${res['hash'] ?? res['torrent_hash'] ?? ''}';
      return h.isEmpty ? null : h;
    }
    if (res is String && RegExp(r'^[0-9a-fA-F]{40}$').hasMatch(res.trim())) {
      return res.trim().toLowerCase();
    }
    return null;
  }
}

class TorrServerException implements Exception {
  const TorrServerException(this.message);
  final String message;
  @override
  String toString() => message;
}

int? _int(Object? v) => switch (v) {
  final num n => n.toInt(),
  final String s => int.tryParse(s.trim()),
  _ => null,
};

List<Object?> _list(Object? v) => v is List ? v : const [];
