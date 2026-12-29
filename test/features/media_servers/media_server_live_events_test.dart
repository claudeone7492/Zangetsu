// The home screen and the server's push channel together: a library change
// that lands while the screen is open makes it re-read its rows, without a
// pull and without the user doing anything.

import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:watch_app/core/media_server/jellyfin_client.dart';
import 'package:watch_app/core/media_server/library_events.dart';
import 'package:watch_app/core/media_server/media_server_models.dart';
import 'package:watch_app/features/media_servers/media_server_home_screen.dart';
import 'package:watch_app/features/media_servers/media_server_library_screen.dart';
import 'package:watch_app/l10n/app_localizations.dart';

void main() {
  const server = MediaServer(
    id: 'srv1',
    kind: MediaServerKind.jellyfin,
    name: 'Home',
    url: 'http://media.test:8096',
    userId: 'u1',
    userName: 'bob',
    token: 'tok',
  );

  late List<String> asked;
  late Map<String, Object> routes;
  late StreamController<LibraryChange> events;

  setUp(() {
    asked = [];
    events = StreamController<LibraryChange>.broadcast();
    LibraryEvents.debugStream = (_) => events.stream;
    routes = {
      '/UserItems/Resume': {
        'Items': [
          {'Id': 'e1', 'Name': 'Pilot', 'Type': 'Episode'},
        ],
      },
      '/Shows/NextUp': {'Items': <Object>[]},
      '/Users/u1/Views': {'Items': <Object>[]},
      '/Users/u1/Items': {
        'Items': [
          {'Id': 'm1', 'Name': 'Dune', 'Type': 'Movie'},
        ],
      },
    };
  });

  tearDown(() {
    LibraryEvents.debugReset();
    events.close();
  });

  JellyfinClient client() => JellyfinClient(
    baseUrl: server.url,
    deviceId: 'dev-1',
    token: server.token,
    httpClient: MockClient((request) async {
      asked.add(request.url.path);
      final body = routes[request.url.path];
      if (body == null) return http.Response('', 404);
      return http.Response(
        jsonEncode(body),
        200,
        headers: {'content-type': 'application/json'},
      );
    }),
  );

  testWidgets('a library change re-reads the rows', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: MediaServerHomeScreen(server: server, client: client()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Pilot'), findsOne);
    final before = asked.where((p) => p == '/UserItems/Resume').length;
    expect(before, 1);

    // The server scanned something in: the next read has it.
    routes['/UserItems/Resume'] = {
      'Items': [
        {'Id': 'e2', 'Name': 'Second Episode', 'Type': 'Episode'},
      ],
    };
    events.add(const LibraryChange(serverId: 'srv1', itemsAdded: true));
    await tester.pumpAndSettle();

    expect(asked.where((p) => p == '/UserItems/Resume').length, before + 1);
    expect(find.text('Second Episode'), findsOne);
    expect(find.text('Pilot'), findsNothing);
  });

  testWidgets('closing the screen stops the listening', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: MediaServerHomeScreen(server: server, client: client()),
      ),
    );
    await tester.pumpAndSettle();
    expect(events.hasListener, isTrue);

    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
    expect(events.hasListener, isFalse);

    // A change after the screen is gone must not reach it.
    final before = asked.where((p) => p == '/UserItems/Resume').length;
    events.add(const LibraryChange(serverId: 'srv1', itemsAdded: true));
    await tester.pumpAndSettle();
    expect(asked.where((p) => p == '/UserItems/Resume').length, before);
  });

  testWidgets('an open library re-reads itself when the server scans', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: MediaServerLibraryScreen(
          server: server,
          library: const MediaLibrary(id: 'lib1', name: 'Films', kind: LibraryKind.movies),
          client: client(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Dune'), findsOne);
    final before = asked.where((p) => p == '/Users/u1/Items').length;
    expect(before, 1);

    routes['/Users/u1/Items'] = {
      'Items': [
        {'Id': 'm2', 'Name': 'Arrival', 'Type': 'Movie'},
      ],
    };
    events.add(const LibraryChange(serverId: 'srv1', libraryIds: {'lib1'}, itemsAdded: true));
    await tester.pumpAndSettle();

    expect(asked.where((p) => p == '/Users/u1/Items').length, before + 1);
    expect(find.text('Arrival'), findsOne);
  });
}
