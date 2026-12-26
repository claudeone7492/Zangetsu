import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:watch_app/core/media_server/jellyfin_client.dart';
import 'package:watch_app/core/media_server/media_server_models.dart';
import 'package:watch_app/features/media_servers/media_server_detail_screen.dart';
import 'package:watch_app/l10n/app_localizations.dart';

/// The watched flag on the detail screen: the tap has to reach the path Jellyfin
/// reads, and the screen has to follow what the server was told.
///
/// The transport is stubbed only because the widget binding replaces
/// `HttpClient` with one that answers 400 for everything; the client above it is
/// covered for real against a socket in `test/core/media_server/`.
void main() {
  late List<String> calls;
  late Map<String, int> statuses;

  const mediaServer = MediaServer(
    id: 'srv1',
    kind: MediaServerKind.jellyfin,
    name: 'Home',
    url: 'http://media.test:8096',
    userId: 'u1',
    userName: 'bob',
    token: 'tok',
  );

  const film = MediaItem(
    id: 'm1',
    name: 'Arrival',
    type: 'Movie',
    runTime: Duration(minutes: 116),
  );

  setUp(() {
    calls = [];
    statuses = {};
  });

  JellyfinClient client() => JellyfinClient(
    baseUrl: mediaServer.url,
    deviceId: 'dev-1',
    token: mediaServer.token,
    httpClient: MockClient((request) async {
      calls.add('${request.method} ${request.url.path}');
      return http.Response('', statuses[request.url.path] ?? 200);
    }),
  );

  Future<void> pump(WidgetTester tester, {MediaItem item = film}) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: MediaServerDetailScreen(
          server: mediaServer,
          item: item,
          client: client(),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// The toggle's own icon: the body has a "Watched" check of its own, so a
  /// bare `byIcon` would find two once the flag is set.
  Finder toggle(IconData icon) => find.descendant(
    of: find.byType(AppBar),
    matching: find.byIcon(icon),
  );

  testWidgets('a film is marked watched, and the server is told', (
    tester,
  ) async {
    await pump(tester);

    expect(toggle(Icons.check_circle_outline_rounded), findsOneWidget);
    expect(find.text('Watched'), findsNothing);

    await tester.tap(find.byTooltip('Watched'));
    await tester.pumpAndSettle();

    expect(calls, ['POST /Users/u1/PlayedItems/m1']);
    expect(find.text('Marked as watched'), findsOneWidget);
    expect(toggle(Icons.check_circle_rounded), findsOneWidget);
    expect(find.text('Watched'), findsOneWidget);
  });

  testWidgets('marking a watched film unwatched deletes the flag', (
    tester,
  ) async {
    await pump(tester, item: film.copyWith(played: true));
    expect(find.text('Watched'), findsOneWidget);

    await tester.tap(find.byTooltip('Watched'));
    await tester.pumpAndSettle();

    expect(calls, ['DELETE /Users/u1/PlayedItems/m1']);
    expect(find.text('Marked unwatched'), findsOneWidget);
    expect(find.text('Watched'), findsNothing);
  });

  testWidgets('a server that refuses the flag says so and changes nothing', (
    tester,
  ) async {
    statuses['/Users/u1/PlayedItems/m1'] = 500;
    await pump(tester);

    await tester.tap(find.byTooltip('Watched'));
    await tester.pumpAndSettle();

    expect(calls, ['POST /Users/u1/PlayedItems/m1']);
    expect(find.textContaining('answered 500'), findsOneWidget);
    expect(toggle(Icons.check_circle_outline_rounded), findsOneWidget);
    expect(find.text('Watched'), findsNothing);
  });

  testWidgets('a series has no played flag of its own to set', (tester) async {
    await pump(
      tester,
      item: const MediaItem(id: 's1', name: 'Dark', type: 'Series'),
    );

    expect(find.byTooltip('Watched'), findsNothing);
    // It still reads its episodes; nothing here writes a played flag.
    expect(calls, isNot(contains('POST /Users/u1/PlayedItems/s1')));
  });
}
