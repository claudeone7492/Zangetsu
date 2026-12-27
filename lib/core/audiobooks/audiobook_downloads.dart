import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:hive/hive.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import '../hive/safe_box.dart';
import 'audiobook_model.dart';

enum AudiobookDownloadState { queued, running, done, failed }

/// One chapter of one book, on this device.
///
/// A book downloads chapter by chapter because that is how it is written: one
/// sound file each, numbered, in a folder named after the book, so the result
/// can be copied to a phone or a player as it stands.
class AudiobookChapterDownload {
  const AudiobookChapterDownload({
    required this.bookId,
    required this.chapter,
    required this.chapters,
    required this.title,
    required this.url,
    required this.headers,
    this.path = '',
    this.bytes = 0,
    this.state = AudiobookDownloadState.queued,
    this.error,
  });

  final String bookId;

  /// Zero-based, as the chapter list is.
  final int chapter;

  /// How many chapters the book had when it was queued. A book with three of
  /// twelve here still lists twelve, so "next chapter" does not stop early.
  final int chapters;

  final String title;
  final String url;
  final Map<String, String> headers;
  final String path;
  final int bytes;
  final AudiobookDownloadState state;
  final String? error;

  String get key => '$bookId#$chapter';

  bool get done => state == AudiobookDownloadState.done && path.isNotEmpty;

  AudiobookChapterDownload copyWith({
    String? path,
    int? bytes,
    AudiobookDownloadState? state,
    String? error,
  }) => AudiobookChapterDownload(
    bookId: bookId,
    chapter: chapter,
    chapters: chapters,
    title: title,
    url: url,
    headers: headers,
    path: path ?? this.path,
    bytes: bytes ?? this.bytes,
    state: state ?? this.state,
    error: error,
  );

  Map<String, Object?> toJson() => {
    'book': bookId,
    'chapter': chapter,
    'chapters': chapters,
    'title': title,
    'url': url,
    'headers': headers,
    if (path.isNotEmpty) 'path': path,
    'bytes': bytes,
    'state': state.name,
    if (error != null) 'error': error,
  };

  factory AudiobookChapterDownload.fromJson(Map<dynamic, dynamic> json) =>
      AudiobookChapterDownload(
        bookId: '${json['book'] ?? ''}',
        chapter: (json['chapter'] as num?)?.toInt() ?? 0,
        chapters: (json['chapters'] as num?)?.toInt() ?? 0,
        title: '${json['title'] ?? ''}',
        url: '${json['url'] ?? ''}',
        headers: (json['headers'] as Map?)?.cast<String, String>() ?? const {},
        path: '${json['path'] ?? ''}',
        bytes: (json['bytes'] as num?)?.toInt() ?? 0,
        state: AudiobookDownloadState.values.firstWhere(
          (s) => s.name == json['state'],
          orElse: () => AudiobookDownloadState.failed,
        ),
        error: json['error'] as String?,
      );
}

/// Chapters in Downloads: queued, written once, and readable with no network.
///
/// This is deliberately its own queue rather than a kind inside the episode
/// downloader: an episode is resolved from a source, retried on another, muxed
/// and renamed, while a chapter is a URL and a file name. Sharing one engine
/// would mean every one of those steps guarding against a case it cannot see.
class AudiobookDownloads {
  AudiobookDownloads({http.Client? client, this.maxAttempts = 3})
    : _client = client ?? http.Client();

  static const boxName = 'audiobook_downloads';

  /// One key in the same box holds the books themselves: a saved book has to be
  /// reopenable with no network, and a second box would be one more thing a
  /// restore has to know about.
  static const _booksKey = 'books';

  /// Books are written under this folder inside the app's documents.
  static const folder = 'Audiobooks';

  static AudiobookDownloads? _instance;

  static AudiobookDownloads get instance => _instance ??= AudiobookDownloads();

  @visibleForTesting
  static set instance(AudiobookDownloads? value) => _instance = value;

  /// Where the files go. Overridden in tests so nothing touches a real device.
  @visibleForTesting
  static String? debugBaseDir;

  final http.Client _client;
  final int maxAttempts;

  Box<Map>? _box;
  final _queue = <String>[];
  final _items = <String, AudiobookChapterDownload>{};
  final _books = <String, Audiobook>{};
  bool _busy = false;

  /// Bumped whenever something lands or fails, so a screen can rebuild.
  final changed = ValueNotifier<int>(0);

  Iterable<AudiobookChapterDownload> get items => _items.values;

  Future<void> initialize() async {
    if (!Hive.isBoxOpen(boxName)) await openBoxSafely<Map>(boxName);
    if (!Hive.isBoxOpen(boxName)) return;
    _box = Hive.box<Map>(boxName);
    for (final e in _box!.toMap().entries) {
      if (e.key == _booksKey) continue;
      final item = AudiobookChapterDownload.fromJson(e.value);
      _items[item.key] = item;
      // A chapter that was mid-write when the app died is not done and not
      // queued: it has to be asked for again.
      if (item.state == AudiobookDownloadState.running) {
        _items[item.key] = item.copyWith(
          state: AudiobookDownloadState.failed,
          error: 'interrupted',
        );
      }
    }
    _books.addAll(_booksFromDisk());
    changed.value++;
  }

  /// Queues the chapters at [which] (every chapter by default) in order.
  ///
  /// Answers how many were new: a chapter already here, or already queued, is
  /// not asked for twice.
  Future<int> downloadBook(
    Audiobook book,
    List<AudiobookChapter> chapters, {
    Iterable<int>? which,
  }) async {
    final wanted = (which ?? Iterable<int>.generate(chapters.length)).where(
      (i) => i >= 0 && i < chapters.length,
    );
    var added = 0;
    for (final i in wanted) {
      final key = '${book.uuid}#$i';
      final have = _items[key];
      if (have != null && have.state != AudiobookDownloadState.failed) continue;
      final chapter = chapters[i];
      if (chapter.url.isEmpty) continue;
      final item = AudiobookChapterDownload(
        bookId: book.uuid,
        chapter: i,
        chapters: chapters.length,
        title: chapter.title,
        url: chapter.url,
        headers: chapter.httpHeaders ?? const {},
      );
      _items[key] = item;
      _books[book.uuid] = book;
      _queue.add(key);
      await _persist(item);
      added++;
    }
    changed.value++;
    unawaited(_pump());
    return added;
  }

  Map<String, List<AudiobookChapterDownload>> savedBooks() {
    final out = <String, List<AudiobookChapterDownload>>{};
    for (final item in _items.values) {
      out.putIfAbsent(item.bookId, () => []).add(item);
    }
    for (final list in out.values) {
      list.sort((a, b) => a.chapter.compareTo(b.chapter));
    }
    return out;
  }

  AudiobookChapterDownload? savedChapter(String bookId, int chapter) {
    final item = _items['$bookId#$chapter'];
    return item?.done == true ? item : null;
  }

  /// The book a saved chapter is from.
  Audiobook? bookOf(AudiobookChapterDownload item) => _books[item.bookId];

  /// A saved book's chapters, as many as the book has: one that is not here has
  /// no address, and the player looks it up when it gets there.
  List<AudiobookChapter> chaptersOf(List<AudiobookChapterDownload> saved) {
    if (saved.isEmpty) return const [];
    final there = {for (final d in saved) d.chapter: d};
    final last = saved.map((d) => d.chapter).fold(0, (a, b) => a > b ? a : b);
    final count = saved.first.chapters;
    return [
      for (var i = 0; i < (count > last ? count : last + 1); i++)
        AudiobookChapter(
          title: there[i]?.title ?? 'Chapter ${i + 1}',
          url: there[i]?.done == true ? there[i]!.path : '',
          httpHeaders: there[i]?.headers,
        ),
    ];
  }

  Future<void> remove(AudiobookChapterDownload item) async {
    _queue.remove(item.key);
    _items.remove(item.key);
    await _box?.delete(item.key);
    if (item.path.isNotEmpty) {
      try {
        final file = File(item.path);
        if (file.existsSync()) await file.delete();
      } catch (_) {
        // A file the user already deleted is already gone.
      }
    }
    if (_items.values.every((i) => i.bookId != item.bookId)) {
      _books.remove(item.bookId);
      await _pruneFolder(item);
    }
    changed.value++;
  }

  Future<void> removeBook(String bookId) async {
    for (final item in [..._items.values]) {
      if (item.bookId == bookId) await remove(item);
    }
  }

  /// Asks again for a chapter that failed, without needing the book's details.
  Future<void> retry(AudiobookChapterDownload item) async {
    if (_items.containsKey(item.key) &&
        _items[item.key]!.state != AudiobookDownloadState.failed) {
      return;
    }
    final again = item.copyWith(state: AudiobookDownloadState.queued);
    _items[again.key] = again;
    _queue.add(again.key);
    await _persist(again);
    changed.value++;
    unawaited(_pump());
  }

  Future<void> _pump() async {
    if (_busy) return;
    _busy = true;
    try {
      while (_queue.isNotEmpty) {
        final key = _queue.removeAt(0);
        final item = _items[key];
        if (item == null || item.state == AudiobookDownloadState.done) continue;
        await _one(item);
      }
    } finally {
      _busy = false;
    }
  }

  Future<void> _one(AudiobookChapterDownload item) async {
    var current = item.copyWith(state: AudiobookDownloadState.running);
    _items[current.key] = current;
    await _persist(current);
    changed.value++;
    String? lastError;
    for (var attempt = 1; attempt <= maxAttempts; attempt++) {
      try {
        final path = await _write(current, attempt);
        current = current.copyWith(
          state: AudiobookDownloadState.done,
          path: path,
          bytes: await File(path).length(),
        );
        _items[current.key] = current;
        await _persist(current);
        changed.value++;
        return;
      } catch (e) {
        lastError = '$e';
        if (attempt < maxAttempts) {
          await Future<void>.delayed(Duration(milliseconds: 300 * attempt));
        }
      }
    }
    current = current.copyWith(
      state: AudiobookDownloadState.failed,
      error: lastError ?? 'failed',
    );
    _items[current.key] = current;
    await _persist(current);
    changed.value++;
  }

  Future<String> _write(AudiobookChapterDownload item, int attempt) async {
    final response = await _client
        .get(Uri.parse(item.url), headers: item.headers)
        .timeout(const Duration(seconds: 60));
    if (response.statusCode != 200) {
      throw _ChapterFailed(
        'chapter ${item.chapter + 1}: server said ${response.statusCode}',
      );
    }
    final type = response.headers['content-type'] ?? '';
    if (type.contains('text/html')) {
      throw _ChapterFailed(
        'chapter ${item.chapter + 1}: the server answered with a page, not sound',
      );
    }
    final dir = await _bookDir(item.bookId);
    if (!dir.existsSync()) await dir.create(recursive: true);
    // Written beside the target and moved once whole, so a half-file never
    // looks like a chapter the player can open.
    final target = File(
      '${dir.path}${Platform.pathSeparator}${_fileName(item)}',
    );
    final part = File('${target.path}.part$attempt');
    await part.writeAsBytes(response.bodyBytes, flush: true);
    if (target.existsSync()) await target.delete();
    return (await part.rename(target.path)).path;
  }

  /// `Audiobooks/<book>/01 - Opening.mp3`, the shape a plain music player reads.
  String _fileName(AudiobookChapterDownload item) {
    final number = (item.chapter + 1).toString().padLeft(2, '0');
    final title = _safe(
      item.title.isEmpty ? 'Chapter ${item.chapter + 1}' : item.title,
    );
    final ext = _extension(item.url, item.headers);
    return '$number - $title$ext';
  }

  Future<Directory> _bookDir(String bookId) async {
    final base =
        debugBaseDir ?? (await getApplicationDocumentsDirectory()).path;
    final book = _books[bookId];
    final name = _safe(book?.title ?? bookId);
    return Directory(
      '$base${Platform.pathSeparator}$folder${Platform.pathSeparator}$name',
    );
  }

  Future<void> _pruneFolder(AudiobookChapterDownload last) async {
    try {
      // The folder is this book's own, so a half-written part left by a failed
      // chapter goes with it. Taken from the file that was here, because the
      // book's name is no longer known at this point.
      final dir = last.path.isEmpty ? null : File(last.path).parent;
      if (dir != null && dir.existsSync()) await dir.delete(recursive: true);
    } catch (_) {
      // Nothing there to tidy.
    }
  }

  Future<void> _persist(AudiobookChapterDownload item) async {
    final box = _box ??= Hive.isBoxOpen(boxName)
        ? Hive.box<Map>(boxName)
        : null;
    await box?.put(item.key, item.toJson());
    if (item.path.isEmpty) return;
    // The book has to outlive the chapter, or a saved book cannot be reopened
    // with no network to look its details up again.
    await _saveBooks();
  }

  Box<Map>? _booksBox() =>
      Hive.isBoxOpen(boxName) ? Hive.box<Map>(boxName) : null;

  Map<String, Audiobook> _booksFromDisk() {
    final box = _booksBox();
    if (box == null) return const {};
    final raw = box.get(_booksKey);
    if (raw is! Map) return const {};
    return {
      for (final e in raw.entries)
        '${e.key}': Audiobook.fromJson(
          Map<String, dynamic>.from(e.value as Map),
        ),
    };
  }

  Future<void> _saveBooks() async {
    final box = _booksBox();
    if (box == null) return;
    await box.put(_booksKey, {
      for (final e in _books.entries) e.key: e.value.toJson(),
    });
  }

  static String _safe(String text) {
    final cleaned = text
        .replaceAll(RegExp(r'[^A-Za-z0-9 ._()\[\]-]+'), '-')
        .trim();
    if (cleaned.isEmpty) return 'book';
    return cleaned.length > 80 ? cleaned.substring(0, 80).trim() : cleaned;
  }

  static String _extension(String url, Map<String, String> headers) {
    final path = Uri.tryParse(url)?.path ?? '';
    final match = RegExp(r'\.([A-Za-z0-9]{2,5})$').firstMatch(path);
    final ext = match?[1]?.toLowerCase();
    const sound = {
      'mp3',
      'm4a',
      'm4b',
      'aac',
      'ogg',
      'oga',
      'opus',
      'flac',
      'wav',
      'mp4',
    };
    if (ext != null && sound.contains(ext)) return '.$ext';
    return '.mp3';
  }
}

class _ChapterFailed implements Exception {
  const _ChapterFailed(this.message);
  final String message;
  @override
  String toString() => message;
}
