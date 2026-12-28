import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:watch_app/core/party/party_lobby.dart';
import 'package:watch_app/core/party/party_social.dart';
import 'package:watch_app/features/watch_together/party_friends_screen.dart';
import 'package:watch_app/l10n/app_localizations.dart';

/// A lobby that never reaches the network.
class _QuietLobby implements PartyLobbyChannel {
  @override
  Future<void> join() async {}

  @override
  Future<void> leave() async {}

  @override
  Future<void> republish() async {}

  @override
  Future<void> askLibrary(String friendId) async {}
}

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    PartySocial.me.value = null;
    PartySocial.friends.value = const [];
    PartySocial.lounges.value = const [];
    await PartySocial.load();
  });

  Widget wrap(Widget child) => MaterialApp(
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: child,
  );

  testWidgets('the screen shows your own code, and adding a friend lists it', (
    tester,
  ) async {
    await tester.pumpWidget(wrap(PartyFriendsScreen(lobby: _QuietLobby())));
    await tester.pumpAndSettle();

    final mine = PartySocial.me.value!.code;
    expect(find.text(mine), findsOneWidget);
    expect(find.textContaining('No friends yet'), findsOneWidget);

    await tester.enterText(find.byType(TextField).first, 'abcd12');
    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();

    expect(PartySocial.friends.value.single.code, 'ABCD12');
    expect(find.text('ABCD12'), findsWidgets);
  });

  testWidgets('a wrong code is refused with a sentence, not a crash', (
    tester,
  ) async {
    await tester.pumpWidget(wrap(PartyFriendsScreen(lobby: _QuietLobby())));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).first, 'abc');
    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();

    expect(PartySocial.friends.value, isEmpty);
    expect(find.textContaining('not a friend code'), findsOneWidget);
  });

  testWidgets('saved lounges are listed with their code', (tester) async {
    await PartySocial.addLounge('Friday', 'GABC234');

    await tester.pumpWidget(wrap(PartyFriendsScreen(lobby: _QuietLobby())));
    await tester.pumpAndSettle();

    expect(find.text('Friday'), findsOneWidget);
    expect(find.text('GABC234'), findsOneWidget);
  });
}
