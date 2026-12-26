import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:watch_app/core/media_server/jellyfin_client.dart';
import 'package:watch_app/core/media_server/media_server_models.dart';
import 'package:watch_app/features/media_servers/media_server_home_screen.dart';
import 'package:watch_app/features/media_servers/media_server_library_screen.dart';
import 'package:watch_app/l10n/app_localizations.dart';

/// The browse screens' rows, empty states and grid, driven by server responses.
///
/// The transport is stubbed here only because the widget binding replaces
/// `HttpClient` with one that answers 400 for everything; the client above it —
/// URLs, headers, decoding, error wording — is covered for real against a socket
/// in `test/core/media_server/jellyfin_client_test.dart`.
void main() {
  late Map<String, Object> routes;
  late MediaServer mediaServer;

  setUp(() {
    routes = {};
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
      final body = routes[request.url.path];
      if (body == null) return http.Response('', 404);
      return http.Response(
        jsonEncode(body),
        200,
        headers: {'content-type': 'application/json'},
      );
    }),
  );

  Future<void> pump(WidgetTester tester, Widget screen) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: screen,
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('the home screen shows what was being watched', (tester) async {
    routes['/UserItems/Resume'] = {
      'Items': [
        {
          'Id': 'e7',
          'Name': 'Episode Seven',
          'Type': 'Episode',
          'ParentIndexNumber': 2,
          'IndexNumber': 1,
          'UserData': {'PlaybackPositionTicks': 300000000},
        },
      ],
    };
    routes['/Shows/NextUp'] = {'Items': <Object>[]};
    routes['/Users/u1/Views'] = {
      'Items': [
        {'Id': 'lib1', 'Name': 'Films', 'CollectionType': 'movies'},
      ],
    };

    await pump(tester, MediaServerHomeScreen(server: mediaServer, client: client()));

    expect(find.text('Continue watching'), findsOneWidget);
    expect(find.text('Episode Seven'), findsOneWidget);
    expect(find.text('S02E01'), findsOneWidget);
    expect(find.text('Films'), findsOneWidget);
    // Nothing next up: the heading stays away rather than sitting empty.
    expect(find.text('Next up'), findsNothing);
  });

  testWidgets('a library with nothing in it says so', (tester) async {
    routes['/Users/u1/Items'] = {'Items': <Object>[]};

    await pump(
      tester,
      MediaServerLibraryScreen(
        server: mediaServer,
        client: client(),
        library: const MediaLibrary(
          id: 'lib1',
          name: 'Films',
          kind: LibraryKind.movies,
        ),
      ),
    );

    expect(find.text('Nothing here yet.'), findsOneWidget);
  });

  testWidgets('a library lists its films', (tester) async {
    routes['/Users/u1/Items'] = {
      'Items': [
        {'Id': 'm1', 'Name': 'Arrival', 'Type': 'Movie', 'ProductionYear': 2016},
        {'Id': 'm2', 'Name': 'Sicario', 'Type': 'Movie', 'ProductionYear': 2015},
      ],
    };

    await pump(
      tester,
      MediaServerLibraryScreen(
        server: mediaServer,
        client: client(),
        library: const MediaLibrary(
          id: 'lib1',
          name: 'Films',
          kind: LibraryKind.movies,
        ),
      ),
    );

    expect(find.text('Arrival'), findsWidgets);
    expect(find.text('Sicario'), findsWidgets);
  });

  testWidgets('a server that answers nothing is reported, with a retry', (
    tester,
  ) async {
    // No routes registered: the fake server answers 404 for everything.

    await pump(tester, MediaServerHomeScreen(server: mediaServer, client: client()));

    expect(find.textContaining('nothing at that address'), findsWidgets);
    expect(find.text('Retry'), findsWidgets);
  });
}
