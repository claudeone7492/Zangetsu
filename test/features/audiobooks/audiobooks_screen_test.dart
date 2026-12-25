import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:watch_app/features/audiobooks/audiobooks_screen.dart';

void main() {
  testWidgets('the screen opens on a prompt, not an empty list', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: AudiobooksScreen()));

    expect(find.text('Search audiobooks'), findsOneWidget);
    expect(
      find.textContaining('Search eight audiobook sources at once'),
      findsOneWidget,
    );
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets('an all-whitespace search never reaches the network', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: AudiobooksScreen()));

    await tester.enterText(find.byType(TextField), '   ');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();

    expect(
      find.textContaining('Search eight audiobook sources at once'),
      findsOneWidget,
    );
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });
}
