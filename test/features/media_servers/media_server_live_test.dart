import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:watch_app/core/media_server/jellyfin_client.dart';
import 'package:watch_app/core/media_server/media_server_models.dart';
import 'package:watch_app/features/media_servers/media_server_live_screen.dart';
import 'package:watch_app/l10n/app_localizations.dart';

void main() {
  const server = MediaServer(
    id: 'srv',
    kind: MediaServerKind.jellyfin,
    name: 'Attic',
    url: 'http://10.0.0.5:8096',
    userId: 'u1',
    userName: 'boss',
    token: 'tok',
  );

  JellyfinClient client(
    Future<http.Response> Function(http.Request) handler,
  ) => JellyfinClient(
    baseUrl: server.url,
    deviceId: 'dev',
    token: server.token,
    httpClient: MockClient(handler),
  );

  Widget wrap(Widget child) => MaterialApp(
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: child,
  );

  test('channels come back as playable items with their programme', () async {
    late Uri asked;
    final api = client((req) async {
      asked = req.url;
      return http.Response(
        jsonEncode({
          'Items': [
            {
              'Id': 'ch1',
              'Name': 'BBC One',
              'Type': 'TvChannel',
              'CurrentProgram': {'Name': 'News at Six'},
              'ImageTags': {'Primary': 'tag1'},
            },
          ],
        }),
        200,
        headers: {'content-type': 'application/json'},
      );
    });

    final channels = await api.liveChannels(server);

    expect(asked.path, '/LiveTv/Channels');
    expect(asked.queryParameters['userId'], 'u1');
    expect(channels, hasLength(1));
    expect(channels.single.name, 'BBC One');
    // The player only opens items it thinks are playable.
    expect(channels.single.isPlayable, isTrue);
    expect(channels.single.imageTag, 'tag1');
  });

  testWidgets('a channel list shows names and opens nothing on its own', (
    tester,
  ) async {
    final api = client(
      (req) async => http.Response(
        jsonEncode({
          'Items': [
            {'Id': 'ch1', 'Name': 'BBC One', 'Type': 'TvChannel'},
            {'Id': 'ch2', 'Name': 'BBC Two', 'Type': 'TvChannel'},
          ],
        }),
        200,
        headers: {'content-type': 'application/json'},
      ),
    );

    await tester.pumpWidget(
      wrap(MediaServerLiveScreen(server: server, client: api)),
    );
    await tester.pumpAndSettle();

    expect(find.text('BBC One'), findsOneWidget);
    expect(find.text('BBC Two'), findsOneWidget);
    expect(find.byType(ListTile), findsNWidgets(2));
  });

  testWidgets('a server with no tuner says so instead of an empty grid', (
    tester,
  ) async {
    final api = client(
      (req) async => http.Response(
        jsonEncode({'Items': <Object>[]}),
        200,
        headers: {'content-type': 'application/json'},
      ),
    );

    await tester.pumpWidget(
      wrap(MediaServerLiveScreen(server: server, client: api)),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('no channels'), findsOneWidget);
    expect(find.byType(ListTile), findsNothing);
  });
}
