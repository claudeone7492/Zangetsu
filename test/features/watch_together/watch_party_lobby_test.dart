import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:watch_app/features/watch_together/ui/watch_party_lobby_screen.dart';
import 'package:watch_app/features/watch_together/watch_together_controller.dart';
import 'package:watch_app/l10n/app_localizations.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('a build without video rooms says so instead of offering them', (
    tester,
  ) async {
    expect(
      WatchTogetherController.isEnabled,
      isFalse,
      reason: 'this test describes the build with video rooms switched off',
    );

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const WatchPartyLobbyScreen(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('switched off in this build'), findsOneWidget);
    expect(find.text('Create a party'), findsNothing);
    expect(find.text('Join with a code'), findsNothing);
    // Friends stay reachable: they are not part of the switched-off rooms.
    expect(find.byIcon(Icons.people_outline_rounded), findsOneWidget);
  });
}
