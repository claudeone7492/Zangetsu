import 'package:flutter/foundation.dart';
import 'package:watch_app/core/audiobooks/audiobook_downloads.dart';
import 'package:watch_app/core/audiobooks/audiobook_model.dart';

/// Downloads without Hive: the details and library screens only ask which
/// chapters are here and queue the rest.
class FakeAudiobookDownloads extends AudiobookDownloads {
  final _changed = ValueNotifier<int>(0);

  /// Chapters "on this device", by `bookId#chapter`.
  final saved = <String>{};

  /// What was queued, in order.
  final queued = <String>[];

  @override
  ValueNotifier<int> get changed => _changed;

  @override
  Future<void> initialize() async {}

  @override
  AudiobookChapterDownload? savedChapter(String bookId, int chapter) {
    if (!saved.contains('$bookId#$chapter')) return null;
    return AudiobookChapterDownload(
      bookId: bookId,
      chapter: chapter,
      chapters: 1,
      title: 'Chapter ${chapter + 1}',
      url: 'https://cdn.test/$chapter.mp3',
      headers: const {},
      path: '/tmp/$bookId-$chapter.mp3',
      state: AudiobookDownloadState.done,
    );
  }

  @override
  Future<int> downloadBook(
    Audiobook book,
    List<AudiobookChapter> chapters, {
    Iterable<int>? which,
  }) async {
    final wanted = which ?? Iterable<int>.generate(chapters.length);
    var added = 0;
    for (final i in wanted) {
      final key = '${book.uuid}#$i';
      if (!saved.add(key)) continue;
      queued.add(key);
      added++;
    }
    _changed.value++;
    return added;
  }
}
