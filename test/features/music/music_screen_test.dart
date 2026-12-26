import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:watch_app/core/music/music_service.dart';
import 'package:watch_app/core/music/music_track.dart';
import 'package:watch_app/features/music/music_screen.dart';
import 'package:watch_app/l10n/app_localizations.dart';

void main() {
  Future<void> pump(
    WidgetTester tester,
    Future<MusicSearchData> Function(String) search,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: MusicScreen(search: search),
      ),
    );
    await tester.pumpAndSettle();
  }

  MusicTrack track(String title, String artist, int seconds) => MusicTrack(
    id: title,
    title: title,
    artist: artist,
    album: 'Album',
    coverUrl: '',
    durationSeconds: seconds,
  );

  testWidgets('a search shows what came back, with the running time', (
    tester,
  ) async {
    final asked = <String>[];
    await pump(tester, (query) async {
      asked.add(query);
      return MusicSearchData(
        tracks: [track('Weightless', 'Marconi Union', 486)],
        artists: const [],
        albums: const [],
        playlists: const [],
      );
    });

    await tester.enterText(find.byType(TextField), 'marconi');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();

    expect(asked, ['marconi']);
    expect(find.text('Weightless'), findsOneWidget);
    expect(find.text('Marconi Union'), findsOneWidget);
    expect(find.text('8:06'), findsOneWidget);
  });

  testWidgets('a search with nothing behind it says so', (tester) async {
    await pump(tester, (_) async => MusicSearchData.empty);

    await tester.enterText(find.byType(TextField), 'zzzz');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();

    expect(find.text('No songs found'), findsOneWidget);
  });

  testWidgets('a blank field asks the service nothing', (tester) async {
    var calls = 0;
    await pump(tester, (_) async {
      calls++;
      return MusicSearchData.empty;
    });

    await tester.enterText(find.byType(TextField), '   ');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();

    expect(calls, 0);
    expect(find.text('No songs found'), findsNothing);
  });

  testWidgets('a search that throws reads as nothing found', (tester) async {
    await pump(tester, (_) async => throw Exception('deezer down'));

    await tester.enterText(find.byType(TextField), 'x');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();

    expect(find.text('No songs found'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
