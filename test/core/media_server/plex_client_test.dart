import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:watch_app/core/media_server/media_server_api.dart';
import 'package:watch_app/core/media_server/media_server_models.dart';
import 'package:watch_app/core/media_server/media_server_store.dart';
import 'package:watch_app/core/media_server/plex_client.dart';

void main() {
  const server = MediaServer(
    id: 'http://10.0.0.5:32400',
    kind: MediaServerKind.plex,
    name: 'Attic',
    url: 'http://10.0.0.5:32400/',
    userId: '',
    userName: '',
    token: 'tok-123',
  );

  PlexClient client(Future<http.Response> Function(http.Request) handler) =>
      PlexClient(
        deviceId: 'dev-1',
        serverUrl: server.url,
        token: server.token,
        httpClient: MockClient(handler),
      );

  http.Response json(Object body, [int code = 200]) => http.Response(
    jsonEncode(body),
    code,
    headers: {'content-type': 'application/json'},
  );

  test('libraries become the shared model, with their kind', () async {
    late Uri asked;
    final c = client((req) async {
      asked = req.url;
      expect(req.headers['X-Plex-Token'], 'tok-123');
      expect(req.headers['Accept'], 'application/json');
      return json({
        'MediaContainer': {
          'Directory': [
            {'key': '1', 'title': 'Films', 'type': 'movie'},
            {'key': '2', 'title': 'Shows', 'type': 'show'},
            {'key': '9', 'title': 'Photos', 'type': 'photo'},
          ],
        },
      });
    });

    final libraries = await c.libraries(server);

    expect(asked.path, '/library/sections');
    expect(libraries.map((l) => l.name), ['Films', 'Shows', 'Photos']);
    expect(libraries.map((l) => l.kind), [
      LibraryKind.movies,
      LibraryKind.shows,
      LibraryKind.mixed,
    ]);
  });

  test('a part-way film keeps its resume point and its watched flag', () async {
    final c = client((req) async {
      expect(req.url.path, '/library/sections/1/all');
      return json({
        'MediaContainer': {
          'Metadata': [
            {
              'ratingKey': '42',
              'type': 'movie',
              'title': 'Arrival',
              'year': 2016,
              'duration': 6960000,
              'viewOffset': 900000,
              'viewCount': 1,
            },
            {'ratingKey': '43', 'type': 'episode', 'title': 'Pilot'},
          ],
        },
      });
    });

    final items = await c.children(server, '1');

    final film = items.firstWhere((i) => i.id == '42');
    expect(film.type, 'Movie');
    expect(film.resumePosition, const Duration(minutes: 15));
    expect(film.played, isTrue);
    expect(film.runTime, const Duration(minutes: 116));
    // A library grid shows films and series; episodes only when asked for.
    expect(items.map((i) => i.type), ['Movie']);

    final withEpisodes = await c.children(
      server,
      '1',
      types: {'Movie', 'Episode'},
    );
    expect(withEpisodes.map((i) => i.type), ['Movie', 'Episode']);
  });

  test(
    'a direct play is the part key with the token, not a transcode',
    () async {
      final c = client((req) async {
        expect(req.url.path, '/library/metadata/42');
        return json({
          'MediaContainer': {
            'Metadata': [
              {
                'ratingKey': '42',
                'Media': [
                  {
                    'Part': [
                      {'key': '/library/parts/9/file.mkv', 'protocol': 'http'},
                    ],
                  },
                ],
              },
            ],
          },
        });
      });

      final target = await c.playbackTarget(server, '42');

      expect(target.hls, isFalse);
      expect(target.url, contains('/library/parts/9/file.mkv'));
      expect(target.url, contains('X-Plex-Token=tok-123'));
      expect(target.headers['X-Plex-Token'], 'tok-123');
    },
  );

  test('marking watched calls scrobble with the library identifier', () async {
    late Uri asked;
    final c = client((req) async {
      asked = req.url;
      return http.Response('', 200);
    });

    await c.setPlayed(server, '42', true);

    expect(asked.path, '/:/scrobble');
    expect(asked.queryParameters['key'], '42');
    expect(asked.queryParameters['identifier'], 'com.plexapp.plugins.library');
  });

  test('a refused token is reported as a sign-in problem', () async {
    final c = client((req) async => json({'error': 'no'}, 401));

    expect(
      () => c.libraries(server),
      throwsA(
        isA<MediaServerException>().having((e) => e.statusCode, 'status', 401),
      ),
    );
  });

  test('servers put a local connection ahead of a relay', () {
    final refs = PlexServerRef.listOf({
      'resources': [
        {
          'name': 'Attic',
          'clientIdentifier': 'abc',
          'provides': 'server',
          'connections': [
            {'uri': 'https://relay.plex.direct:8443', 'relay': true},
            {'uri': 'http://10.0.0.5:32400', 'local': true},
          ],
        },
        {
          'name': 'Not a server',
          'clientIdentifier': 'xyz',
          'provides': 'client',
          'connections': [
            {'uri': 'http://1.2.3.4:32500'},
          ],
        },
      ],
    });

    expect(refs, hasLength(1));
    expect(refs.single.name, 'Attic');
    expect(refs.single.url, 'http://10.0.0.5:32400');
  });

  test('the store hands a Plex entry a Plex client', () {
    final api = MediaServerStore.clientFor(server);
    expect(api, isA<MediaServerApi>());
    expect(api, isA<PlexClient>());
  });
}
