import 'package:flutter_test/flutter_test.dart';
import 'package:watch_app/core/audiobooks/audiobook_player.dart';

import '../../support/fake_audiobook_scraper.dart';

void main() {
  group('BookProgress', () {
    test('survives a round trip through JSON', () {
      final mark = BookProgress(
        book: bookOf('a', title: 'Dune'),
        chapter: 3,
        position: const Duration(minutes: 42, seconds: 7),
        chapterTitle: 'Chapter 4',
        at: DateTime(2026, 12, 10, 21, 42),
      );
      final back = BookProgress.fromJson(mark.toJson())!;

      expect(back.book.uuid, 'a');
      expect(back.book.title, 'Dune');
      expect(back.chapter, 3);
      expect(back.position, const Duration(minutes: 42, seconds: 7));
      expect(back.chapterTitle, 'Chapter 4');
      expect(back.at, DateTime(2026, 12, 10, 21, 42));
    });

    test('a record without a book is dropped rather than half-restored', () {
      expect(BookProgress.fromJson(const {}), isNull);
      expect(BookProgress.fromJson(const {'book': 'nope'}), isNull);
      expect(
        BookProgress.fromJson(const {
          'book': {'uuid': ''},
        }),
        isNull,
      );
    });
  });

  test('clockOf prints hours only when there are hours', () {
    expect(clockOf(Duration.zero), '0:00');
    expect(clockOf(const Duration(seconds: 9)), '0:09');
    expect(clockOf(const Duration(minutes: 12, seconds: 5)), '12:05');
    expect(clockOf(const Duration(hours: 1, minutes: 2, seconds: 3)), '1:02:03');
  });

  test('playableChapters swaps in a downloaded file and keeps the rest', () {
    final chapters = chaptersOf(3);
    final playable = playableChapters(
      chapters,
      localPath: (i) => i == 1 ? '/tmp/one.mp3' : null,
    );

    expect(playable[0].url, chapters[0].url);
    expect(playable[1].url, '/tmp/one.mp3');
    expect(playable[1].title, chapters[1].title);
    expect(playable[2].url, chapters[2].url);
  });
}
