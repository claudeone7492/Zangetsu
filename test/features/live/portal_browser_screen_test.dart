import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:watch_app/core/di/injector.dart';
import 'package:watch_app/core/live/xtream_api.dart';
import 'package:watch_app/core/live/xtream_account_store.dart';
import 'package:watch_app/features/live/portal_browser_screen.dart';

/// A panel that answers from memory, in the shape the real one does.
class _Panel extends XtreamApi {
  _Panel()
    : super(dio: Dio());

  static final _account = XtreamAccount(
    id: 'a1',
    host: 'http://panel.test',
    username: 'user',
    password: 'pass',
    label: 'Test line',
  );

  @override
  Future<List<XtreamCategory>> categories(
    XtreamAccount account,
    XtreamKind kind,
  ) async => switch (kind) {
    XtreamKind.live => const [XtreamCategory(id: '10', name: 'News')],
    XtreamKind.vod => const [XtreamCategory(id: '20', name: 'Films')],
    XtreamKind.series => const [XtreamCategory(id: '30', name: 'Drama')],
  };

  @override
  Future<List<XtreamStream>> streams(
    XtreamAccount account,
    XtreamKind kind, {
    String? categoryId,
  }) async => switch (kind) {
    XtreamKind.live => const [
      XtreamStream(id: '1', name: 'One News', kind: XtreamKind.live),
    ],
    XtreamKind.vod => const [
      XtreamStream(
        id: '2',
        name: 'A Film',
        kind: XtreamKind.vod,
        year: '1999',
        rating: '7.5',
      ),
    ],
    XtreamKind.series => const [
      XtreamStream(id: '3', name: 'A Series', kind: XtreamKind.series),
    ],
  };

  @override
  String liveUrl(XtreamAccount account, XtreamStream stream) =>
      'http://panel.test/live/user/pass/${stream.id}.m3u8';

  @override
  String vodUrl(XtreamAccount account, XtreamStream stream) =>
      'http://panel.test/movie/user/pass/${stream.id}.mp4';

  @override
  Future<XtreamSeriesInfo> seriesInfo(
    XtreamAccount account,
    String seriesId,
  ) async => const XtreamSeriesInfo(
    seasons: [
      XtreamSeason(
        number: 1,
        episodes: [
          XtreamEpisode(
            id: '900',
            title: 'Pilot',
            season: 1,
            number: 1,
            container: 'mp4',
          ),
        ],
      ),
    ],
  );
}

void main() {
  late _Panel panel;

  setUp(() {
    panel = _Panel();
    sl.registerSingleton<XtreamApi>(panel);
  });
  tearDown(() => sl.reset());

  Widget app(Widget child) => MaterialApp(home: child);

  testWidgets('the panel opens on its live channels, under its categories', (
    tester,
  ) async {
    await tester.pumpWidget(
      app(PortalBrowserScreen(account: _Panel._account)),
    );
    await tester.pumpAndSettle();

    expect(find.text('Test line'), findsOneWidget);
    expect(find.text('One News'), findsOneWidget);
    // The panel's own category names, plus the "All" that always exists.
    expect(find.widgetWithText(ChoiceChip, 'News'), findsOneWidget);
    expect(find.widgetWithText(ChoiceChip, 'All'), findsOneWidget);
  });

  testWidgets('Movies is a poster grid with the panel year and rating', (
    tester,
  ) async {
    await tester.pumpWidget(
      app(PortalBrowserScreen(account: _Panel._account)),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Movies'));
    await tester.pumpAndSettle();

    expect(find.text('A Film'), findsOneWidget);
    expect(find.textContaining('1999'), findsOneWidget);
    expect(find.widgetWithText(ChoiceChip, 'Films'), findsOneWidget);
  });

  testWidgets('a series opens on its seasons and episodes', (tester) async {
    await tester.pumpWidget(
      app(PortalBrowserScreen(account: _Panel._account)),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Series'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('A Series'));
    await tester.pumpAndSettle();

    expect(find.widgetWithText(ChoiceChip, 'Season 1'), findsOneWidget);
    expect(find.text('E1 · Pilot'), findsOneWidget);
  });

  testWidgets('search narrows the open list without another panel read', (
    tester,
  ) async {
    await tester.pumpWidget(
      app(PortalBrowserScreen(account: _Panel._account)),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'nothing like it');
    await tester.pumpAndSettle();
    expect(find.text('One News'), findsNothing);
    expect(find.textContaining('Nothing matching'), findsOneWidget);
  });
}
