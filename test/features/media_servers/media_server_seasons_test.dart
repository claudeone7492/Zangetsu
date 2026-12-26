import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:watch_app/core/media_server/jellyfin_client.dart';
import 'package:watch_app/core/media_server/media_server_models.dart';
import 'package:watch_app/features/media_servers/media_server_detail_screen.dart';
import 'package:watch_app/l10n/app_localizations.dart';

/// A series is browsed one season at a time: the picker names the server's own
/// seasons, and choosing one asks for that season's episodes instead of the
/// flat list of everything the show ever aired.
void main() {
  late List<Uri> asked;
  late MediaServer mediaServer;

  setUp(() {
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

  /// Path and season together, because one path serves every season.
  JellyfinClient client(Map<String, Object> bySeason) => JellyfinClient(
    baseUrl: mediaServer.url,
    deviceId: 'dev-1',
    token: mediaServer.token,
    httpClient: MockClient((request) async {
      asked.add(request.url);
      final season = request.url.queryParameters['seasonId'];
      final body = request.url.path == '/Shows/s1/Seasons'
          ? bySeason['seasons']
          : bySeason[season];
      if (body == null) return http.Response('', 404);
      return http.Response(
        jsonEncode(body),
        200,
        headers: {'content-type': 'application/json'},
      );
    }),
  );

  const series = MediaItem(id: 's1', name: 'Severance', type: 'Series');

  Map<String, Object> routes() => {
    'seasons': {
      'Items': [
        {'Id': 'se1', 'Name': 'Season 1', 'Type': 'Season', 'IndexNumber': 1},
        {'Id': 'se2', 'Name': 'Season 2', 'Type': 'Season', 'IndexNumber': 2},
      ],
    },
    'se1': {
      'Items': [
        {
          'Id': 'e1',
          'Name': 'Good News About Hell',
          'Type': 'Episode',
          'ParentIndexNumber': 1,
          'IndexNumber': 1,
        },
      ],
    },
    'se2': {
      'Items': [
        {
          'Id': 'e9',
          'Name': 'Hello, Ms. Cobel',
          'Type': 'Episode',
          'ParentIndexNumber': 2,
          'IndexNumber': 1,
        },
      ],
    },
  };

  Future<void> pump(WidgetTester tester, Map<String, Object> bySeason) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: MediaServerDetailScreen(
          server: mediaServer,
          item: series,
          client: client(bySeason),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('a series lists its seasons, and starts on the first', (
    tester,
  ) async {
    await pump(tester, routes());

    expect(find.text('Season 1'), findsOneWidget);
    expect(find.text('Season 2'), findsOneWidget);
    expect(find.text('Good News About Hell'), findsOneWidget);
    expect(find.text('Hello, Ms. Cobel'), findsNothing);

    final firstEpisodes = asked.lastWhere(
      (uri) => uri.path == '/Shows/s1/Episodes',
    );
    expect(firstEpisodes.queryParameters['seasonId'], 'se1');
  });

  testWidgets('choosing another season asks for that season, not every season', (
    tester,
  ) async {
    await pump(tester, routes());

    await tester.tap(find.text('Season 2'));
    await tester.pumpAndSettle();

    final secondEpisodes = asked.lastWhere(
      (uri) => uri.path == '/Shows/s1/Episodes',
    );
    expect(secondEpisodes.queryParameters['seasonId'], 'se2');
    expect(find.text('Hello, Ms. Cobel'), findsOneWidget);
    expect(find.text('Good News About Hell'), findsNothing);
  });

  testWidgets('a series with one season shows no picker at all', (tester) async {
    final bySeason = routes();
    await pump(tester, {
      'seasons': {
        'Items': [
          {'Id': 'se1', 'Name': 'Season 1', 'Type': 'Season', 'IndexNumber': 1},
        ],
      },
      'se1': bySeason['se1']!,
    });

    expect(find.text('Season 1'), findsNothing);
    expect(find.text('Good News About Hell'), findsOneWidget);
  });
}
