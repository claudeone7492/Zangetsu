import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:watch_app/core/mode/content_mode.dart';
import 'package:watch_app/core/zmode/zmode_prefs.dart';
import 'package:watch_app/features/shell/mode_bar.dart';

void main() {
  testWidgets('shows exactly four content modes and reports the pick', (t) async {
    ContentMode? mode;
    StreamKind? kind;
    await t.pumpWidget(MaterialApp(home: Scaffold(
      body: ModeBar(
        open: true,
        current: (ContentMode.anime, StreamKind.anime),
        onMusic: () {},
        onAudiobooks: () {},
        onRadio: () {},
        onLiveTv: () {},
        onPicked: (m, k) { mode = m; kind = k; },
      ),
    )));
    expect(find.text('Anime'), findsOneWidget);
    expect(find.text('Movie/TV'), findsOneWidget);
    expect(find.text('Manga'), findsOneWidget);
    expect(find.text('Novel'), findsOneWidget);
    expect(find.text('Sources'), findsNothing);
    expect(find.text('Streaming'), findsNothing);
    await t.tap(find.text('Movie/TV'));
    expect(mode, ContentMode.anime);
    expect(kind, StreamKind.movie);
    await t.tap(find.text('Manga'));
    expect(mode, ContentMode.manga);
  });

  testWidgets('offers Live TV beside the modes and reports the tap', (
    t,
  ) async {
    var opened = 0;
    await t.pumpWidget(MaterialApp(home: Scaffold(
      body: ModeBar(
        open: true,
        current: (ContentMode.anime, StreamKind.anime),
        onMusic: () {},
        onAudiobooks: () {},
        onRadio: () {},
        onLiveTv: () => opened++,
        onPicked: (_, _) {},
      ),
    )));
    // The user's content list is Anime / Movie / Manga / Novel / Shorts /
    // Live TV, so the bar carries the destination too — not just the dock menu.
    expect(find.text('Shorts'), findsOneWidget);
    expect(find.text('Live TV'), findsOneWidget);
    await t.tap(find.text('Live TV'));
    expect(opened, 1);
  });

  testWidgets('closed bar ignores taps', (t) async {
    var picked = 0;
    await t.pumpWidget(MaterialApp(home: Scaffold(
      body: ModeBar(
        open: false,
        current: (ContentMode.anime, StreamKind.anime),
        onMusic: () {},
        onAudiobooks: () {},
        onRadio: () {},
        onLiveTv: () {},
        onPicked: (_, _) => picked++,
      ),
    )));
    await t.tap(find.text('Manga'), warnIfMissed: false);
    expect(picked, 0);
  });

  testWidgets('the listening destinations sit in one row, Live TV last', (
    t,
  ) async {
    var music = 0;
    var books = 0;
    var radio = 0;
    var live = 0;
    await t.pumpWidget(MaterialApp(home: Scaffold(
      body: ModeBar(
        open: true,
        current: (ContentMode.anime, StreamKind.anime),
        onMusic: () => music++,
        onAudiobooks: () => books++,
        onRadio: () => radio++,
        onLiveTv: () => live++,
        onPicked: (_, _) {},
      ),
    )));
    // Music, Audiobooks, Radio, Live TV — the media list's order, and the pill
    // carries all four rather than only the two that existed when it was drawn.
    for (final label in ['Music', 'Audiobooks', 'Radio', 'Live TV']) {
      expect(find.text(label), findsOneWidget, reason: label);
    }
    final xs = [for (final l in ['Music', 'Audiobooks', 'Radio', 'Live TV'])
      t.getCenter(find.text(l)).dx];
    expect(xs, orderedEquals([...xs]..sort()));
    expect(
      modeChoices.map((c) => c.mode).toSet(),
      {
        ContentMode.anime,
        ContentMode.manga,
        ContentMode.novel,
        ContentMode.shorts,
      },
    );
    await t.tap(find.text('Music'));
    expect((music, books, radio, live), (1, 0, 0, 0));
    await t.tap(find.text('Audiobooks'));
    expect((music, books, radio, live), (1, 1, 0, 0));
    await t.tap(find.text('Radio'));
    expect((music, books, radio, live), (1, 1, 1, 0));
    await t.tap(find.text('Live TV'));
    expect((music, books, radio, live), (1, 1, 1, 1));
  });
}
