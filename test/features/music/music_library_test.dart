import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:watch_app/core/music/music_library.dart';
import 'package:watch_app/core/music/music_track.dart';
import 'package:watch_app/features/music/music_library_screen.dart';
import 'package:watch_app/l10n/app_localizations.dart';

void main() {
  MusicTrack track(String id, String title) => MusicTrack(
    id: id,
    title: title,
    artist: 'Frank Ocean',
    album: 'Blonde',
    coverUrl: '',
    durationSeconds: 200,
  );

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    MusicLibrary.history.value = const [];
    await MusicLibrary.initialize();
    // the store is a singleton that loads once; empty it through its own API
    for (final saved in MusicLibrary.likes) {
      MusicLibrary.setLiked(saved.track, false);
    }
  });

  Future<void> pump(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const MusicLibraryScreen(),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('an empty library says so rather than showing empty shelves', (
    tester,
  ) async {
    await pump(tester);

    expect(find.text('No songs found'), findsOneWidget);
  });

  testWidgets('a liked song shows up under Favourites', (tester) async {
    MusicLibrary.setLiked(track('1', 'Nikes'), true);

    await pump(tester);

    expect(find.text('Favourites'), findsWidgets);
    expect(find.text('Nikes'), findsOneWidget);
    expect(find.byIcon(Icons.favorite_rounded), findsOneWidget);
  });

  testWidgets('tapping the heart takes the song back out', (tester) async {
    MusicLibrary.setLiked(track('2', 'Ivy'), true);
    await pump(tester);

    await tester.tap(find.byIcon(Icons.favorite_rounded));
    await tester.pumpAndSettle();

    expect(MusicLibrary.isLiked('2'), isFalse);
    expect(find.text('No songs found'), findsOneWidget);
  });

  testWidgets('what you heard last is listed under History', (tester) async {
    MusicLibrary.history.value = [
      LikedSong(track('3', 'Pink + White'), DateTime(2026, 12, 10)),
    ];

    await pump(tester);

    expect(find.text('History'), findsOneWidget);
    expect(find.text('Pink + White'), findsOneWidget);
  });
}
