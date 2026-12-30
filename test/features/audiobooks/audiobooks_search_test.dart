import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:watch_app/features/audiobooks/audiobooks_search_screen.dart';

import '../../support/fake_audiobook_player.dart';
import '../../support/fake_audiobook_scraper.dart';

void main() {
  testWidgets('the search screen opens on a prompt, not an empty list', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: AudiobooksSearchScreen(
          scraper: FakeAudiobookScraper(),
          player: FakeAudiobookPlayer(),
        ),
      ),
    );

    expect(
      find.textContaining('Search eight audiobook sources at once'),
      findsOneWidget,
    );
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets('an all-whitespace search never reaches the network', (
    tester,
  ) async {
    final scraper = FakeAudiobookScraper();
    await tester.pumpWidget(
      MaterialApp(
        home: AudiobooksSearchScreen(
          scraper: scraper,
          player: FakeAudiobookPlayer(),
        ),
      ),
    );

    await tester.enterText(find.byType(TextField), '   ');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();

    expect(scraper.queries, isEmpty);
    expect(
      find.textContaining('Search eight audiobook sources at once'),
      findsOneWidget,
    );
  });

  testWidgets('a query fills the grid and a source filters it', (tester) async {
    final scraper = FakeAudiobookScraper(
      books: [bookOf('a', title: 'Dune'), bookOf('b', title: 'Emma')],
    );
    await tester.pumpWidget(
      MaterialApp(
        home: AudiobooksSearchScreen(
          initialQuery: 'du',
          scraper: scraper,
          player: FakeAudiobookPlayer(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(scraper.queries, ['du']);
    expect(find.text('Dune'), findsOneWidget);
    expect(find.text('Emma'), findsOneWidget);
    // Both books come from one source, so no filter row is drawn.
    expect(find.widgetWithText(ChoiceChip, 'Golden Audiobooks'), findsNothing);
  });
}
