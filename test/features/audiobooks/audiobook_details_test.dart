import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:watch_app/core/audiobooks/audiobook_player.dart';
import 'package:watch_app/features/audiobooks/audiobook_details_screen.dart';

import '../../support/fake_audiobook_downloads.dart';
import '../../support/fake_audiobook_player.dart';
import '../../support/fake_audiobook_scraper.dart';

void main() {
  Widget wrap(Widget child) => MaterialApp(home: child);

  testWidgets('a book lists its chapters and starts one when tapped', (
    tester,
  ) async {
    final book = bookOf('a', title: 'Dune');
    final player = FakeAudiobookPlayer();
    await tester.pumpWidget(
      wrap(
        AudiobookDetailsScreen(
          book,
          scraper: FakeAudiobookScraper(chapterCount: 4),
          player: player,
          downloads: FakeAudiobookDownloads(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Dune'), findsOneWidget);
    expect(find.text('A Writer'), findsOneWidget);
    expect(find.text('4 chapters'), findsOneWidget);
    expect(find.text('Listen'), findsOneWidget);

    await tester.tap(find.text('Chapter 2'));
    await tester.pumpAndSettle();

    expect(player.calls.first, 'play:a:4:1');
    expect(find.text('Now playing'), findsOneWidget);
  });

  testWidgets('a part-read book offers Resume at the saved chapter', (
    tester,
  ) async {
    final book = bookOf('a', title: 'Dune');
    final player = FakeAudiobookPlayer(
      recents: [
        BookProgress(
          book: book,
          chapter: 1,
          position: const Duration(minutes: 4),
          chapterTitle: 'Chapter 2',
          at: DateTime(2026, 12, 10),
        ),
      ],
    );
    await tester.pumpWidget(
      wrap(
        AudiobookDetailsScreen(
          book,
          scraper: FakeAudiobookScraper(),
          player: player,
          downloads: FakeAudiobookDownloads(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Resume'), findsOneWidget);
    expect(find.textContaining('Chapter 2 · 4:00'), findsOneWidget);

    await tester.tap(find.text('Resume'));
    await tester.pumpAndSettle();
    expect(player.calls.first, 'play:a:3:1');
  });

  testWidgets('download queues the whole book and marks it here', (
    tester,
  ) async {
    final downloads = FakeAudiobookDownloads();
    await tester.pumpWidget(
      wrap(
        AudiobookDetailsScreen(
          bookOf('a', title: 'Dune'),
          scraper: FakeAudiobookScraper(chapterCount: 3),
          player: FakeAudiobookPlayer(),
          downloads: downloads,
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Download'));
    // The toast that confirms the queue is on a timer: let it fire and go.
    await tester.pump();
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();

    expect(downloads.queued, ['a#0', 'a#1', 'a#2']);
    expect(find.text('Downloaded'), findsOneWidget);
    expect(find.byIcon(Icons.download_done_rounded), findsWidgets);
  });
}
