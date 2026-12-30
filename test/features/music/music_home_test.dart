import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:watch_app/core/music/music_library.dart';
import 'package:watch_app/core/music/music_track.dart';
import 'package:watch_app/core/music/yt_music.dart';
import 'package:watch_app/features/music/music_home_screen.dart';
import 'package:watch_app/l10n/app_localizations.dart';

void main() {
  MusicTrack track(String id, {String? title}) => MusicTrack(
    id: id,
    title: title ?? 'Song $id',
    artist: 'Frank Ocean',
    album: 'Blonde',
    coverUrl: '',
    durationSeconds: 200,
  );

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await MusicLibrary.initialize();
    for (final p in MusicLibrary.playlists) {
      MusicLibrary.deletePlaylist(p.id);
    }
    for (final l in MusicLibrary.likes) {
      MusicLibrary.setLiked(l.track, false);
    }
    MusicLibrary.clearHistory();
  });

  Future<void> pump(WidgetTester tester, Future<YtHome> Function() home) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: MusicHomeScreen(home: home),
      ),
    );
    await tester.pumpAndSettle();
  }

  YtHome populated() => YtHome(
    moods: const [
      YtMood(title: 'Chill', browseId: 'm1'),
      YtMood(title: 'Workout', browseId: 'm2'),
    ],
    shelves: [
      YtShelf(
        title: 'Quick picks',
        items: [
          for (var i = 0; i < 6; i++)
            YtItem(
              kind: YtKind.song,
              id: 'q$i',
              videoId: 'v$i',
              title: 'Pick $i',
              thumb: 'https://lh3.googleusercontent.com/p$i',
            ),
        ],
      ),
      YtShelf(
        title: 'New albums',
        items: const [
          YtItem(kind: YtKind.album, id: 'al1', title: 'Blonde'),
        ],
      ),
    ],
  );

  testWidgets('the home is populated from the library and the shelves', (
    tester,
  ) async {
    MusicLibrary.setLiked(track('a', title: 'Nikes'), true);
    MusicLibrary.recordPlay(track('h', title: 'White Ferrari'));
    MusicLibrary.createPlaylist('Late night', tracks: [track('p1')]);

    await pump(tester, () async => populated());

    // The four doors, with their counts.
    expect(find.text('Library'), findsOneWidget);
    expect(find.text('Browse'), findsOneWidget);
    expect(find.text('History'), findsOneWidget);
    expect(find.text('Liked songs'), findsWidgets);
    expect(find.text('1 song'), findsWidgets);

    // What you played last, what you saved, and the moods.
    expect(find.text('Recently played'), findsOneWidget);
    expect(find.text('White Ferrari'), findsOneWidget);
    expect(find.text('Your playlists'), findsOneWidget);
    expect(find.text('Late night'), findsOneWidget);
    expect(find.text('Moods'), findsOneWidget);
    expect(find.text('Chill'), findsOneWidget);
    expect(find.text('All moods & genres'), findsOneWidget);

    // And YouTube Music's own shelves under all of it, further down the list.
    final page = find.byType(ListView).first;
    await tester.dragUntilVisible(
      find.text('Quick picks'),
      page,
      const Offset(0, -200),
    );
    expect(find.text('Quick picks'), findsOneWidget);
    expect(find.text('Pick 0'), findsOneWidget);
    await tester.dragUntilVisible(
      find.text('New albums'),
      page,
      const Offset(0, -200),
    );
    expect(find.text('New albums'), findsOneWidget);
    expect(find.text('Blonde'), findsOneWidget);
  });

  testWidgets('a home that cannot be reached still shows the library half', (
    tester,
  ) async {
    MusicLibrary.setLiked(track('a', title: 'Nikes'), true);

    await pump(tester, () async => throw YtMusicError('offline'));

    expect(find.text('Library'), findsOneWidget);
    expect(find.text("Couldn't reach YouTube Music"), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
  });

  testWidgets('nothing saved yet leaves the shelves out, not empty gaps', (
    tester,
  ) async {
    await pump(tester, () async => const YtHome());

    expect(find.text('Recently played'), findsNothing);
    expect(find.text('Your playlists'), findsNothing);
    expect(find.text('Moods'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
