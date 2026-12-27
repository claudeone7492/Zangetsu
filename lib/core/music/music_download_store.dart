import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'music_track.dart';

/// Minimal offline queue for the ported music module.
///
/// VyseTV reused its video `Downloads` engine; Zangetsu's downloader is built
/// around `DownloadRecord` (episode/source shaped) and carries no music kind,
/// so the port keeps the same call surface — `DownloadRequest` in,
/// `DownloadItem` out — over a small JSON index beside the audio files.
enum DownloadKind { video, music }

/// Where an item sits in the queue. `path != null` still means finished, so
/// callers written before this existed keep working.
enum DownloadStatus { queued, running, done, failed }

class DownloadRequest {
  const DownloadRequest({
    required this.title,
    required this.url,
    this.detail = '',
    this.poster,
    this.kind = DownloadKind.video,
    this.extension = 'bin',
    this.meta = const <String, dynamic>{},
  });

  final String title;
  final String url;
  final String detail;
  final String? poster;
  final DownloadKind kind;
  final String extension;
  final Map<String, dynamic> meta;
}

class DownloadItem {
  DownloadItem({
    required this.id,
    required this.title,
    required this.url,
    required this.kind,
    this.detail = '',
    this.poster,
    this.extension = 'bin',
    this.meta = const <String, dynamic>{},
    this.path,
    this.durationMs = 0,
  }) : status = path != null ? DownloadStatus.done : DownloadStatus.queued;

  final String id;
  final String title;
  final String url;
  final DownloadKind kind;
  final String detail;
  final String? poster;
  final String extension;
  final Map<String, dynamic> meta;

  /// Local file once written; null while queued or failed.
  String? path;
  final int durationMs;

  DownloadStatus status;
  int received = 0;
  int total = 0;

  bool get done => path != null;

  /// 0..1, or null while the server has not said how large the file is.
  double? get progress =>
      total <= 0 ? null : (received / total).clamp(0.0, 1.0).toDouble();

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'url': url,
    'kind': kind.name,
    'detail': detail,
    'poster': poster,
    'extension': extension,
    'meta': meta,
    'path': path,
    'durationMs': durationMs,
  };

  static DownloadItem? fromJson(Map<String, dynamic> j) {
    final id = j['id'] as String?;
    final url = j['url'] as String?;
    if (id == null || url == null) return null;
    return DownloadItem(
      id: id,
      title: (j['title'] as String?) ?? '',
      url: url,
      kind: DownloadKind.values.firstWhere(
        (k) => k.name == j['kind'],
        orElse: () => DownloadKind.video,
      ),
      detail: (j['detail'] as String?) ?? '',
      poster: j['poster'] as String?,
      extension: (j['extension'] as String?) ?? 'bin',
      meta: Map<String, dynamic>.from(j['meta'] as Map? ?? const {}),
      path: j['path'] as String?,
      durationMs: (j['durationMs'] as num?)?.toInt() ?? 0,
    );
  }
}

/// Resolves a fresh stream address at download time, so queued music never
/// holds an expiring URL.
typedef MusicResolver =
    Future<({String url, Map<String, String> headers})?> Function(
      DownloadItem item,
    );

class Downloads extends ChangeNotifier {
  Downloads._();

  static final Downloads instance = Downloads._();

  /// Set by the music module so queued tracks resolve on their own.
  static MusicResolver? resolveMusic;

  final List<DownloadItem> _items = [];
  List<DownloadItem> get items => List.unmodifiable(_items);

  /// Music entries only, newest first — what the downloads screen lists.
  List<DownloadItem> get musicItems => _items
      .where((i) => i.kind == DownloadKind.music)
      .toList()
      .reversed
      .toList();

  Directory? _dir;
  bool _ready = false;

  Future<void> initialize() async {
    if (_ready) return;
    _ready = true;
    try {
      final root = await getApplicationDocumentsDirectory();
      _dir = Directory(p.join(root.path, 'music_downloads'));
      await _dir!.create(recursive: true);
      final index = File(p.join(_dir!.path, 'index.json'));
      if (await index.exists()) {
        final raw = jsonDecode(await index.readAsString());
        for (final entry in (raw as List)) {
          final item = DownloadItem.fromJson(Map<String, dynamic>.from(entry));
          if (item != null) _items.add(item);
        }
      }
    } catch (_) {
      _dir = null;
    }
  }

  Future<void> _save() async {
    final dir = _dir;
    if (dir == null) return;
    try {
      await File(
        p.join(dir.path, 'index.json'),
      ).writeAsString(jsonEncode([for (final i in _items) i.toJson()]));
    } catch (_) {}
  }

  /// The saved entry for [url], or null.
  DownloadItem? savedMusic(String url) => _items
      .where((i) => i.kind == DownloadKind.music && i.url == url && i.done)
      .firstOrNull;

  /// Bytes actually on disk across every finished item.
  int get bytesOnDisk =>
      _items.where((i) => i.done).fold<int>(0, (sum, i) => sum + i.received);

  bool get hasActive => _items.any(
    (i) =>
        i.status == DownloadStatus.queued || i.status == DownloadStatus.running,
  );

  Future<DownloadItem> add(DownloadRequest r) async {
    await initialize();
    final item = DownloadItem(
      id: '${r.kind.name}:${r.url}',
      title: r.title,
      url: r.url,
      kind: r.kind,
      detail: r.detail,
      poster: r.poster,
      extension: r.extension,
      meta: r.meta,
    );
    _items.add(item);
    await _save();
    notifyListeners();
    unawaited(_download(item));
    return item;
  }

  /// Queues every request not already queued or saved; returns how many were new.
  Future<int> addAll(List<DownloadRequest> requests) async {
    await initialize();
    var queued = 0;
    for (final r in requests) {
      if (_items.any((i) => i.kind == r.kind && i.url == r.url)) continue;
      await add(r);
      queued++;
    }
    return queued;
  }

  Future<void> remove(DownloadItem item) async {
    _items.remove(item);
    final path = item.path;
    if (path != null) {
      try {
        await File(path).delete();
      } catch (_) {}
    }
    await _save();
    notifyListeners();
  }

  /// Re-queues a failed item. A finished item is left alone.
  Future<void> retry(DownloadItem item) async {
    if (item.done || item.status == DownloadStatus.running) return;
    item.status = DownloadStatus.queued;
    item.received = 0;
    item.total = 0;
    notifyListeners();
    await _download(item);
  }

  /// Deletes every finished file and forgets the entries.
  Future<void> clearFinished() async {
    for (final item in _items.where((i) => i.done).toList()) {
      _items.remove(item);
      final path = item.path;
      if (path != null) {
        try {
          await File(path).delete();
        } catch (_) {}
      }
    }
    await _save();
    notifyListeners();
  }

  Future<void> _download(DownloadItem item) async {
    final dir = _dir;
    if (dir == null) return;
    item.status = DownloadStatus.running;
    notifyListeners();
    try {
      String url = item.url;
      var headers = const <String, String>{};
      final resolver = item.kind == DownloadKind.music ? resolveMusic : null;
      if (resolver != null) {
        final resolved = await resolver(item);
        if (resolved == null) {
          item.status = DownloadStatus.failed;
          notifyListeners();
          return;
        }
        url = resolved.url;
        headers = resolved.headers;
      }
      final target = p.join(
        dir.path,
        '${item.id.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_')}.${item.extension}',
      );
      final client = http.Client();
      try {
        final response = await client.send(
          http.Request('GET', Uri.parse(url))..headers.addAll(headers),
        );
        if (response.statusCode != 200) {
          item.status = DownloadStatus.failed;
          notifyListeners();
          return;
        }
        item.total = response.contentLength ?? 0;
        final sink = File(target).openWrite();
        await for (final chunk in response.stream) {
          sink.add(chunk);
          item.received += chunk.length;
          notifyListeners();
        }
        await sink.close();
        item.path = target;
        item.status = DownloadStatus.done;
        await _save();
        notifyListeners();
      } finally {
        client.close();
      }
    } catch (_) {
      item.status = DownloadStatus.failed;
      notifyListeners();
    }
  }
}

/// Re-exported so `music_downloads.dart` can rebuild tracks from an item.
typedef MusicTrackJson = MusicTrack;
