import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:watch_app/core/media_server/jellyfin_client.dart';
import 'package:watch_app/core/media_server/media_server_models.dart';
import 'package:watch_app/features/media_servers/media_server_home_screen.dart';
import 'package:watch_app/l10n/app_localizations.dart';

/// The server home screen's search field: what it asks for, what it says when
/// the server has nothing, and that clearing it gives the rows back.
///
/// The transport is stubbed here only because the widget binding replaces
/// `HttpClient`; the query the client builds is covered against a socket in
/// `test/core/media_server/jellyfin_client_test.dart`.
void main() {
  late Map<String, Object> routes;
  late List<Uri> asked;
  late MediaServer mediaServer;

  setUp(() {
    routes = {};
    asked = [];
    mediaServer = const MediaServer(
      id: 'srv1',
      kind: MediaServerKind.jellyfin,
      name: 'Home',
      url: 'http://media.test:8096',
      userId: 'u1',
      userName: 'bob',
      token: 'tok',
    );
  });

  JellyfinClient client() => JellyfinClient(
    baseUrl: mediaServer.url,
    deviceId: 'dev-1',
    token: mediaServer.token,
    httpClient: MockClient((request) async {
      asked.add(request.url);
      final body = routes[request.url.path];
      if (body == null) return http.Response('', 404);
      return http.Response(
        jsonEncode(body),
        200,
        headers: {'content-type': 'application/json'},
      );
    }),
  );

  Future<void> pump(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: MediaServerHomeScreen(server: mediaServer, client: client()),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// Types a term and lets the debounce pass and the answer land.
  Future<void> search(WidgetTester tester, String term) async {
    await tester.enterText(find.byType(TextField).first, term);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
  }

  void emptyRows() {
    routes['/UserItems/Resume'] = {'Items': <Object>[]};
    routes['/Shows/NextUp'] = {'Items': <Object>[]};
    routes['/Users/u1/Views'] = {'Items': <Object>[]};
  }

  testWidgets('a search with no matches says so, for the term asked', (
    tester,
  ) async {
    emptyRows();
    routes['/Items'] = {'Items': <Object>[]};
    await pump(tester);

    await search(tester, 'zzz');

    expect(find.text('No results for "zzz"'), findsOneWidget);
    final ask = asked.lastWhere((uri) => uri.path == '/Items');
    expect(ask.queryParameters['searchTerm'], 'zzz');
    expect(ask.queryParameters['IncludeItemTypes'], 'Movie,Series');
  });

  testWidgets('a search that matches lists the title, and clearing restores the rows', (
    tester,
  ) async {
    emptyRows();
    routes['/Items'] = {
      'Items': [
        {'Id': 'm1', 'Name': 'Amélie', 'Type': 'Movie', 'ProductionYear': 2001},
      ],
    };
    await pump(tester);

    await search(tester, 'Amélie');

    expect(find.widgetWithText(ListTile, 'Amélie'), findsOneWidget);
    expect(find.text('2001'), findsOneWidget);

    await tester.tap(find.byTooltip('Clear'));
    await tester.pumpAndSettle();

    expect(find.widgetWithText(ListTile, 'Amélie'), findsNothing);
    expect(find.text('Libraries'), findsOneWidget);
  });

  testWidgets('typing once asks the server once, after the typing stops', (
    tester,
  ) async {
    emptyRows();
    routes['/Items'] = {'Items': <Object>[]};
    await pump(tester);

    await tester.enterText(find.byType(TextField).first, 'a');
    await tester.pump(const Duration(milliseconds: 100));
    await tester.enterText(find.byType(TextField).first, 'ar');
    await tester.pump(const Duration(milliseconds: 100));
    await tester.enterText(find.byType(TextField).first, 'arr');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();

    final searches = [
      for (final uri in asked)
        if (uri.path == '/Items') uri.queryParameters['searchTerm'],
    ];
    expect(searches, ['arr']);
  });
}
