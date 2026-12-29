// A Seerr client against a real local instance: the tests speak the same JSON
// Overseerr and Jellyseerr send, and check what goes out as well as what comes
// back — the API key header, the request body, the season default.

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:watch_app/core/media_server/seerr_client.dart';

/// Overseerr's shape for one request: the media object carries the ids, the
/// title lives at the title endpoint.
Map<String, Object?> requestJson({
  required int id,
  required int tmdbId,
  String mediaType = 'movie',
  int status = 2,
}) => {
  'id': id,
  'status': status,
  'media': {'id': 900 + id, 'tmdbId': tmdbId, 'mediaType': mediaType},
};

class Fake {
  late HttpServer server;
  final seen = <String>[];
  final sent = <String>[];
  final keys = <String?>[];

  /// What `/api/v1/request` answers; the tests replace it to show a different
  /// state (an empty list, a pending row, a refusal).
  List<Map<String, Object?>> requests = [
    requestJson(id: 1, tmdbId: 603),
    requestJson(id: 2, tmdbId: 1399, mediaType: 'tv', status: 1),
  ];

  int status = 200;
  Map<String, Object?> refusal = const {'message': 'Request already exists'};

  String get base => 'http://127.0.0.1:${server.port}';

  Future<void> start() async {
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((req) async {
      final path = req.uri.path;
      seen.add('$path?${req.uri.query}');
      keys.add(req.headers.value('x-api-key'));
      final body = await utf8.decoder.bind(req).join();
      if (body.isNotEmpty) sent.add(body);
      req.response.headers.contentType = ContentType.json;

      Future<void> answer(Object? json, [int code = 200]) async {
        req.response.statusCode = code;
        req.response.write(jsonEncode(json));
        await req.response.close();
      }

      if (req.method == 'POST' && path == '/api/v1/request') {
        if (status != 200) return answer(refusal, status);
        return answer({'id': 42, 'status': 1}, 201);
      }
      switch (path) {
        case '/api/v1/request':
          if (status != 200) return answer(refusal, status);
          return answer({
            'pageInfo': {
              'pages': 1,
              'pageSize': 20,
              'results': requests.length,
            },
            'results': requests,
          });
        case '/api/v1/search':
          return answer({
            'results': [
              {
                'mediaType': 'movie',
                'id': 603,
                'title': 'The Matrix',
                'releaseDate': '1999-03-31',
                'posterPath': '/matrix.jpg',
              },
              {
                'mediaType': 'tv',
                'id': 1399,
                'name': 'Game of Thrones',
                'firstAirDate': '2011-04-17',
              },
              {'mediaType': 'person', 'id': 287, 'name': 'Keanu Reeves'},
            ],
          });
        case '/api/v1/movie/603':
          return answer({'title': 'The Matrix', 'posterPath': '/matrix.jpg'});
        case '/api/v1/tv/1399':
          return answer({'name': 'Game of Thrones', 'posterPath': '/got.jpg'});
      }
      answer({'message': 'Not Found'}, 404);
    });
  }

  Future<void> stop() => server.close(force: true);
}

void main() {
  late Fake fake;

  setUp(() async {
    fake = Fake();
    await fake.start();
  });

  tearDown(() => fake.stop());

  SeerrClient client() => SeerrClient(baseUrl: fake.base, apiKey: 'k-123');

  group('address', () {
    test('a bare host gets https and loses its trailing slash', () {
      expect(
        SeerrClient.normalize('requests.example.com'),
        'https://requests.example.com',
      );
      expect(SeerrClient.normalize(' http://box:5055/ '), 'http://box:5055');
      expect(SeerrClient.normalize(''), '');
    });

    test('a poster is fetched through the instance proxy', () {
      expect(
        client().posterUrl('/matrix.jpg'),
        '${fake.base}/image/tmdb/matrix.jpg',
      );
      expect(client().posterUrl(null), isNull);
    });
  });

  group('requests', () {
    test(
      'each row is named by its title endpoint and carries the key',
      () async {
        final list = await client().requests();
        expect(list.map((r) => r.title), ['The Matrix', 'Game of Thrones']);
        expect(list.map((r) => r.mediaType), ['movie', 'tv']);
        expect(list.first.posterPath, '/matrix.jpg');
        expect(list.first.statusLabel, 'Approved');
        expect(list.last.statusLabel, 'Pending approval');
        expect(list.last.isOpen, isTrue);
        expect(fake.keys, everyElement('k-123'));
        expect(fake.seen.first, contains('/api/v1/request?take=20'));
      },
    );

    test('a title the instance will not name keeps its row', () async {
      fake.requests = [requestJson(id: 3, tmdbId: 555)];
      final list = await client().requests();
      expect(list.single.title, 'TMDB #555');
      expect(list.single.posterPath, isNull);
    });

    test('a row without a media id is dropped, not shown as a blank', () async {
      fake.requests = [
        {
          'id': 9,
          'status': 2,
          'media': {'tmdbId': 0, 'mediaType': 'movie'},
        },
        requestJson(id: 4, tmdbId: 603),
      ];
      final list = await client().requests();
      expect(list.map((r) => r.id), [4]);
    });

    test('a refused key says so', () async {
      fake.status = 401;
      await expectLater(
        client().requests(),
        throwsA(
          isA<SeerrException>().having(
            (e) => e.message,
            'message',
            'The API key was refused.',
          ),
        ),
      );
    });
  });

  group('asking', () {
    test('a film is asked for by its TMDB id', () async {
      final id = await client().request(mediaId: 603, mediaType: 'movie');
      expect(id, 42);
      expect(jsonDecode(fake.sent.last), {
        'mediaType': 'movie',
        'mediaId': 603,
      });
    });

    test('a show asks for every season by default', () async {
      await client().request(mediaId: 1399, mediaType: 'tv');
      expect(jsonDecode(fake.sent.last), {
        'mediaType': 'tv',
        'mediaId': 1399,
        'seasons': 'all',
      });
    });

    test("the instance's own refusal is carried, not replaced", () async {
      fake.status = 400;
      await expectLater(
        client().request(mediaId: 603, mediaType: 'movie'),
        throwsA(
          isA<SeerrException>().having(
            (e) => e.message,
            'message',
            'Request already exists',
          ),
        ),
      );
    });
  });

  group('search', () {
    test('films and shows come back; people are dropped', () async {
      final hits = await client().search('matrix');
      expect(hits.map((h) => h.title), ['The Matrix', 'Game of Thrones']);
      expect(hits.first.year, '1999');
      expect(hits.last.year, '2011');
      expect(fake.seen.last, contains('query=matrix'));
    });

    test('an empty query asks nothing', () async {
      expect(await client().search('   '), isEmpty);
      expect(fake.seen, isEmpty);
    });
  });
}
