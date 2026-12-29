// The party lobby in both states: with no backend (this app's cloud project
// unreachable) it explains itself; with one it offers the two ways in.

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

  tearDown(() {
    WatchTogetherController.configure(backend: false);
  });

  Future<void> pumpLobby(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const WatchPartyLobbyScreen(),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('no backend: the lobby says why, and friends stay reachable', (
    tester,
  ) async {
    WatchTogetherController.configure(backend: false);
    expect(WatchTogetherController.isEnabled, isFalse);

    await pumpLobby(tester);

    expect(find.textContaining('cloud backend'), findsOneWidget);
    expect(find.text('Create a party'), findsNothing);
    expect(find.text('Join with a code'), findsNothing);
    // Friends stay reachable: they are not part of the rooms.
    expect(find.byIcon(Icons.people_outline_rounded), findsOneWidget);
  });

  testWidgets('with a backend the lobby offers create and join', (tester) async {
    WatchTogetherController.configure(backend: true);
    expect(WatchTogetherController.isEnabled, isTrue);

    await pumpLobby(tester);

    expect(find.text('Create a party'), findsOneWidget);
    expect(find.text('Join with a code'), findsOneWidget);
    expect(find.textContaining('cloud backend'), findsNothing);
  });

  test('the capability flips with the backend, and notifies once', () {
    WatchTogetherController.configure(backend: false);
    var notifications = 0;
    void listen() => notifications++;
    WatchTogetherController.enabled.addListener(listen);
    addTearDown(() => WatchTogetherController.enabled.removeListener(listen));

    WatchTogetherController.configure(backend: false); // no change, no notify
    expect(notifications, 0);

    WatchTogetherController.configure(backend: true);
    expect(WatchTogetherController.isEnabled, isTrue);
    expect(notifications, 1);

    WatchTogetherController.configure(backend: true); // already true
    expect(notifications, 1);
  });
}
