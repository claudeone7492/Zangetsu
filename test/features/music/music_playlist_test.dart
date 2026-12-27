import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:watch_app/core/music/music_library.dart';
import 'package:watch_app/core/music/music_track.dart';
import 'package:watch_app/core/music/yt_music.dart';
import 'package:watch_app/features/music/music_playlist_import_screen.dart';
import 'package:watch_app/features/music/music_playlist_screen.dart';
import 'package:watch_app/l10n/app_localizations.dart';

void main() {
  MusicTrack track(String id) => MusicTrack(
    id: id,
    title: 'Song $id',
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
  });

  Widget wrap(Widget child) => MaterialApp(
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: child,
  );

  group('playlist screen', () {
    testWidgets('lists the songs in order and shows the count', (tester) async {
      final id = MusicLibrary.createPlaylist(
        'Late night',
        tracks: [track('a'), track('b'), track('c')],
      );
      await tester.pumpWidget(wrap(MusicPlaylistScreen(playlistId: id)));
      await tester.pumpAndSettle();

      expect(find.text('Late night'), findsOneWidget);
      expect(find.text('Song a'), findsOneWidget);
      expect(find.text('Song c'), findsOneWidget);
      expect(find.text('3'), findsOneWidget);
    });

    testWidgets('removing a song writes the shorter list', (tester) async {
      final id = MusicLibrary.createPlaylist(
        'Late night',
        tracks: [track('a'), track('b')],
      );
      await tester.pumpWidget(wrap(MusicPlaylistScreen(playlistId: id)));
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(Icons.close_rounded).first);
      await tester.pumpAndSettle();

      expect(MusicLibrary.playlist(id)!.tracks.map((t) => t.id), ['b']);
    });

    testWidgets('an empty playlist says so instead of an empty list', (
      tester,
    ) async {
      final id = MusicLibrary.createPlaylist('Nothing here');
      await tester.pumpWidget(wrap(MusicPlaylistScreen(playlistId: id)));
      await tester.pumpAndSettle();

      expect(find.textContaining('No songs'), findsOneWidget);
      expect(find.byType(ReorderableListView), findsNothing);
    });

    testWidgets('a deleted playlist leaves the screen rather than crashing', (
      tester,
    ) async {
      final id = MusicLibrary.createPlaylist('Gone', tracks: [track('a')]);
      await tester.pumpWidget(wrap(MusicPlaylistScreen(playlistId: id)));
      await tester.pumpAndSettle();

      MusicLibrary.deletePlaylist(id);
      await tester.pumpAndSettle();

      expect(find.text('Gone'), findsNothing);
    });
  });

  group('playlist import', () {
    testWidgets('a bare word is not a playlist, so it says what to paste', (
      tester,
    ) async {
      await tester.pumpWidget(wrap(const MusicPlaylistImportScreen()));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), 'not a link');
      await tester.tap(find.byType(FilledButton).first);
      await tester.pumpAndSettle();

      expect(find.textContaining('Paste a YouTube'), findsWidgets);
    });

    testWidgets('a link loads, then keeping it creates the playlist', (
      tester,
    ) async {
      final loaded = <String>[];
      String? keptName;
      List<MusicTrack>? keptTracks;

      await tester.pumpWidget(
        wrap(
          MusicPlaylistImportScreen(
            loader: (id) async {
              loaded.add(id);
              return const YtPlaylist(
                id: 'PL123',
                title: 'Deep cuts',
                author: 'Ayman',
                tracks: [
                  YtItem(
                    kind: YtKind.song,
                    id: 'song-1',
                    title: 'One',
                    videoId: 'v1',
                  ),
                  YtItem(
                    kind: YtKind.song,
                    id: 'song-2',
                    title: 'Two',
                    videoId: 'v2',
                  ),
                ],
              );
            },
            onKeep: (name, tracks) {
              keptName = name;
              keptTracks = tracks;
              return 'made-id';
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byType(TextField),
        'https://music.youtube.com/playlist?list=PL123',
      );
      await tester.tap(find.byType(FilledButton).first);
      await tester.pumpAndSettle();

      expect(loaded, ['PL123']);
      expect(find.text('Deep cuts'), findsOneWidget);

      await tester.tap(find.text('Keep as my playlist'));
      await tester.pumpAndSettle();

      expect(keptName, 'Deep cuts');
      expect(keptTracks, hasLength(2));
    });

    testWidgets('a private playlist reports why instead of an empty list', (
      tester,
    ) async {
      await tester.pumpWidget(
        wrap(
          MusicPlaylistImportScreen(
            loader: (_) async => throw YtPlaylistUnavailable(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), 'PLprivate');
      await tester.tap(find.byType(FilledButton).first);
      await tester.pumpAndSettle();

      expect(find.textContaining('private'), findsOneWidget);
    });
  });
}
