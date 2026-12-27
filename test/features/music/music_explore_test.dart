import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:watch_app/core/music/yt_music.dart';
import 'package:watch_app/features/music/music_explore_screen.dart';
import 'package:watch_app/l10n/app_localizations.dart';

void main() {
  Widget wrap(Widget child) => MaterialApp(
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: child,
  );

  const charts = [
    YtShelf(
      title: 'Top songs',
      items: [
        YtItem(kind: YtKind.song, id: 's1', title: 'First', videoId: 'v1'),
        YtItem(kind: YtKind.song, id: 's2', title: 'Second', videoId: 'v2'),
      ],
    ),
  ];
  const newReleases = [
    YtShelf(
      title: 'New albums',
      items: [YtItem(kind: YtKind.album, id: 'AL1', title: 'Blonde')],
    ),
  ];
  const moods = [
    ('Moods & moments', [YtMood(title: 'Chill', browseId: 'FEmusic_mood_chill')]),
    ('Genres', [YtMood(title: 'Jazz', browseId: 'FEmusic_genre_jazz')]),
  ];

  testWidgets('charts, new releases and moods all render from one load', (
    tester,
  ) async {
    await tester.pumpWidget(
      wrap(
        MusicExploreScreen(
          charts: () async => charts,
          newReleases: () async => newReleases,
          moods: () async => moods,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Top songs'), findsOneWidget);
    expect(find.text('New albums'), findsOneWidget);
    expect(find.text('Chill'), findsOneWidget);
    expect(find.text('Jazz'), findsOneWidget);
    expect(find.text('First'), findsOneWidget);
  });

  testWidgets('a mood opens its own shelves', (tester) async {
    String? asked;
    await tester.pumpWidget(
      wrap(
        MusicExploreScreen(
          charts: () async => const [],
          newReleases: () async => const [],
          moods: () async => moods,
          moodLoader: (mood) async {
            asked = mood.browseId;
            return const [
              YtShelf(
                title: 'Chill playlists',
                items: [YtItem(kind: YtKind.playlist, id: 'PL9', title: 'Slow')],
              ),
            ];
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Chill'));
    await tester.pumpAndSettle();

    expect(asked, 'FEmusic_mood_chill');
    expect(find.text('Slow'), findsOneWidget);
  });

  testWidgets('an empty answer says so rather than showing blank space', (
    tester,
  ) async {
    await tester.pumpWidget(
      wrap(
        MusicExploreScreen(
          charts: () async => const [],
          newReleases: () async => const [],
          moods: () async => const [],
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('No results'), findsWidgets);
  });

  testWidgets('a failed load says so instead of spinning forever', (
    tester,
  ) async {
    await tester.pumpWidget(
      wrap(
        MusicExploreScreen(
          charts: () async => throw Exception('offline'),
          newReleases: () async => const [],
          moods: () async => const [],
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.text('No results'), findsOneWidget);
  });
}
