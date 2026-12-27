import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:watch_app/features/settings/phone_link_screen.dart';
import 'package:watch_app/l10n/app_localizations.dart';

void main() {
  Widget app() => MaterialApp(
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: const PhoneLinkScreen(),
  );

  testWidgets('offers the link, and the other way round', (tester) async {
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();

    expect(find.text('Show the link code'), findsOneWidget);
    expect(find.text("Copy another device's setup"), findsOneWidget);
    expect(find.textContaining('same Wi-Fi'), findsOneWidget);
  });

  testWidgets('copying a setup asks for an address and a code', (tester) async {
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();

    await tester.tap(find.text("Copy another device's setup"));
    await tester.pumpAndSettle();

    expect(find.widgetWithText(TextField, 'Address'), findsOneWidget);
    expect(find.widgetWithText(TextField, 'Code'), findsOneWidget);
  });
}
