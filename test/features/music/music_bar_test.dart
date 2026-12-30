import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:watch_app/core/music/music_track.dart';
import 'package:watch_app/features/music/music_bar.dart';
import 'package:watch_app/l10n/app_localizations.dart';

import '../../support/fake_music_view.dart';

void main() {
  MusicTrack track(String title, String artist) => MusicTrack(
    id: title,
    title: title,
    artist: artist,
    album: 'Blonde',
    coverUrl: '',
    durationSeconds: 200,
  );

  Future<void> pump(
    WidgetTester tester,
    FakeMusicView view, {
    VoidCallback? onOpen,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: const SizedBox.expand(),
          bottomNavigationBar: MusicBar(view: view, onOpen: onOpen),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('with nothing playing the bar takes no room', (tester) async {
    await pump(tester, FakeMusicView());

    expect(find.text('Nikes'), findsNothing);
    expect(tester.getSize(find.byType(MusicBar)).height, 0);
  });

  testWidgets('a playing song shows its name and artist on every screen', (
    tester,
  ) async {
    await pump(
      tester,
      FakeMusicView(queue: [track('Nikes', 'Frank Ocean')], at: 0),
    );

    expect(find.text('Nikes'), findsOneWidget);
    expect(find.text('Frank Ocean'), findsOneWidget);
    expect(find.byIcon(Icons.play_arrow_rounded), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
  });

  testWidgets('the bar pauses without leaving the page', (tester) async {
    final view = FakeMusicView(queue: [track('Nikes', 'Frank Ocean')], at: 0);
    await pump(tester, view);

    await tester.tap(find.byIcon(Icons.play_arrow_rounded));
    await tester.pumpAndSettle();

    expect(view.playing, isTrue);
    expect(find.byIcon(Icons.pause_rounded), findsOneWidget);
  });

  testWidgets('tapping the bar opens the player', (tester) async {
    var opened = 0;
    await pump(
      tester,
      FakeMusicView(queue: [track('Nikes', 'Frank Ocean')], at: 0),
      onOpen: () => opened++,
    );

    await tester.tap(find.text('Nikes'));
    await tester.pumpAndSettle();

    expect(opened, 1);
  });
}
