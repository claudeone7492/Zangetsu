import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:watch_app/features/audiobooks/audiobook_player_screen.dart';

import '../../support/fake_audiobook_player.dart';
import '../../support/fake_audiobook_scraper.dart';

void main() {
  Widget wrap(Widget child) => MaterialApp(home: child);

  /// The player is a tall page: give the test a phone-shaped surface so the
  /// speed and sleep pills are on screen, as they are on a real phone.
  Future<void> pumpPlayer(WidgetTester tester, FakeAudiobookPlayer player) async {
    tester.view.physicalSize = const Size(900, 1700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(wrap(AudiobookPlayerScreen(player: player)));
    await tester.pumpAndSettle();
  }

  FakeAudiobookPlayer playing() => FakeAudiobookPlayer()
    ..book = bookOf('a', title: 'Dune')
    ..chapters = chaptersOf(4)
    ..chapter = 1
    ..playing = true
    ..duration.value = const Duration(minutes: 30)
    ..position.value = const Duration(minutes: 5);

  testWidgets('the player shows the book, the chapter and the clock', (
    tester,
  ) async {
    await pumpPlayer(tester, playing());

    expect(find.text('Dune'), findsOneWidget);
    expect(find.text('Chapter 2'), findsWidgets);
    expect(find.text('5:00'), findsOneWidget);
    expect(find.text('30:00'), findsOneWidget);
  });

  testWidgets('pause and play go through the player', (tester) async {
    final player = playing();
    await pumpPlayer(tester, player);

    await tester.tap(find.byIcon(Icons.pause_rounded));
    await tester.pumpAndSettle();
    expect(player.playing, isFalse);

    await tester.tap(find.byIcon(Icons.play_arrow_rounded));
    await tester.pumpAndSettle();
    expect(player.playing, isTrue);
  });

  testWidgets('chapter controls skip and step', (tester) async {
    final player = playing();
    await pumpPlayer(tester, player);

    await tester.tap(find.byIcon(Icons.skip_next_rounded));
    await tester.pumpAndSettle();
    expect(player.chapter, 2);

    await tester.tap(find.byIcon(Icons.forward_30_rounded));
    await tester.pumpAndSettle();
    expect(player.position.value, const Duration(minutes: 5, seconds: 30));

    // Past five seconds, "previous" restarts this chapter before it steps back.
    await tester.tap(find.byIcon(Icons.skip_previous_rounded));
    await tester.pumpAndSettle();
    expect(player.chapter, 2);
    expect(player.position.value, Duration.zero);
  });

  testWidgets('the speed pill walks the ring', (tester) async {
    final player = playing();
    await pumpPlayer(tester, player);

    expect(find.text('1×'), findsOneWidget);
    await tester.tap(find.text('1×'));
    await tester.pumpAndSettle();
    expect(player.speed, 1.25);
    expect(find.text('1.25×'), findsOneWidget);
  });

  testWidgets('the sleep sheet sets a timer, or the end of the chapter', (
    tester,
  ) async {
    final player = playing();
    await pumpPlayer(tester, player);

    await tester.tap(find.text('Sleep'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('30 minutes'));
    await tester.pumpAndSettle();
    expect(player.calls, contains('sleep:30'));

    await tester.tap(find.byIcon(Icons.bedtime_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.text('End of this chapter'));
    await tester.pumpAndSettle();
    expect(player.sleepAtChapterEnd, isTrue);
  });

  testWidgets('the queue lists every chapter and jumps to one', (tester) async {
    final player = playing();
    await pumpPlayer(tester, player);

    await tester.tap(find.byIcon(Icons.list_rounded));
    await tester.pumpAndSettle();
    expect(find.text('4 chapters'), findsOneWidget);

    await tester.tap(find.text('Chapter 4').last);
    await tester.pumpAndSettle();
    expect(player.chapter, 3);
  });
}
