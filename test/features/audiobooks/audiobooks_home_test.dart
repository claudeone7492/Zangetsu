import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:watch_app/core/audiobooks/audiobook_player.dart';
import 'package:watch_app/features/audiobooks/audiobooks_home_screen.dart';

import '../../support/fake_audiobook_player.dart';
import '../../support/fake_audiobook_scraper.dart';

void main() {
  Widget wrap(Widget child) => MaterialApp(home: child);

  testWidgets('the home screen opens on shelves, not on a search field', (
    tester,
  ) async {
    final scraper = FakeAudiobookScraper(books: [bookOf('a', title: 'Dune')]);
    await tester.pumpWidget(
      wrap(
        AudiobooksHomeScreen(
          scraper: scraper,
          player: FakeAudiobookPlayer(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Audiobooks'), findsOneWidget);
    expect(find.text('Start somewhere'), findsOneWidget);
    expect(find.text('Fantasy'), findsWidgets);
    expect(find.text('Popular right now'), findsOneWidget);
    expect(find.text('Dune'), findsWidgets);
    // Eight shelves asked their own question rather than one empty page.
    expect(scraper.queries, contains('bestseller'));
    expect(scraper.queries, contains('science fiction'));
  });

  testWidgets('a book already started is offered first, with its chapter', (
    tester,
  ) async {
    final book = bookOf('a', title: 'Dune');
    final player = FakeAudiobookPlayer(
      recents: [
        BookProgress(
          book: book,
          chapter: 2,
          position: const Duration(minutes: 12, seconds: 5),
          chapterTitle: 'Chapter 3',
          at: DateTime(2026, 12, 10, 9),
        ),
      ],
    );
    await tester.pumpWidget(
      wrap(
        AudiobooksHomeScreen(
          scraper: FakeAudiobookScraper(books: [book]),
          player: player,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Continue listening'), findsOneWidget);
    expect(find.text('Chapter 3'), findsWidgets);
  });

  testWidgets('an idea chip searches for itself', (tester) async {
    final scraper = FakeAudiobookScraper(books: [bookOf('a', title: 'Dune')]);
    await tester.pumpWidget(
      wrap(
        AudiobooksHomeScreen(scraper: scraper, player: FakeAudiobookPlayer()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Thriller').first);
    await tester.pumpAndSettle();

    expect(scraper.queries, contains('Thriller'));
    expect(find.text('Dune'), findsWidgets);
  });

  testWidgets('the search action opens the search screen', (tester) async {
    await tester.pumpWidget(
      wrap(
        AudiobooksHomeScreen(
          scraper: FakeAudiobookScraper(),
          player: FakeAudiobookPlayer(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.search_rounded).first);
    await tester.pumpAndSettle();

    expect(find.text('Search eight audiobook sources at once'), findsOneWidget);
  });
}
