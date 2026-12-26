import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:watch_app/core/music/music_track.dart';
import 'package:watch_app/features/music/music_collection_screen.dart';
import 'package:watch_app/features/music/music_screen.dart';
import 'package:watch_app/core/music/music_service.dart';
import 'package:watch_app/l10n/app_localizations.dart';

void main() {
  Future<void> pump(WidgetTester tester, Widget home) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: home,
      ),
    );
    await tester.pumpAndSettle();
  }

  MusicTrack track(String title, int seconds) => MusicTrack(
    id: title,
    title: title,
    artist: 'Artist',
    album: 'Album',
    coverUrl: '',
    durationSeconds: seconds,
  );

  testWidgets('an album lists its tracks under its own name', (tester) async {
    await pump(
      tester,
      MusicCollectionScreen(
        title: 'Blonde',
        subtitle: 'Frank Ocean',
        coverUrl: '',
        load: () async => [track('Nikes', 314), track('Ivy', 249)],
      ),
    );

    expect(find.text('Blonde'), findsOneWidget);
    expect(find.text('Frank Ocean'), findsOneWidget);
    expect(find.text('Nikes'), findsOneWidget);
    expect(find.text('5:14'), findsOneWidget);
  });

  testWidgets('an album with nothing behind it says so', (tester) async {
    await pump(
      tester,
      MusicCollectionScreen(
        title: 'Empty',
        subtitle: '',
        coverUrl: '',
        load: () async => const [],
      ),
    );

    expect(find.text('No results'), findsOneWidget);
  });

  testWidgets('a loader that throws reads as nothing found', (tester) async {
    await pump(
      tester,
      MusicCollectionScreen(
        title: 'Broken',
        subtitle: '',
        coverUrl: '',
        load: () async => throw Exception('deezer down'),
      ),
    );

    expect(find.text('No results'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a searched album is tappable and opens itself', (tester) async {
    await pump(
      tester,
      MusicScreen(
        search: (_) async => MusicSearchData(
          tracks: const [],
          artists: const [],
          albums: const [
            MusicAlbum(
              id: 'a1',
              title: 'Blonde',
              artistName: 'Frank Ocean',
              coverUrl: '',
              releaseDate: '',
              trackCount: 17,
              tracks: [],
            ),
          ],
          playlists: const [],
        ),
      ),
    );

    await tester.enterText(find.byType(TextField), 'blonde');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();

    expect(find.text('Blonde'), findsOneWidget);
    await tester.tap(find.text('Blonde'));
    await tester.pumpAndSettle();

    // The pushed screen carries the album's own name in its bar.
    expect(find.widgetWithText(AppBar, 'Blonde'), findsOneWidget);
  });
}
