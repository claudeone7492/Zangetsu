import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:watch_app/core/media_server/jellyfin_client.dart';
import 'package:watch_app/core/media_server/media_server_models.dart';

/// A real Jellyfin answers these paths; these tests answer them from a socket
/// on loopback, so the client's URL building, headers and decoding are
/// exercised for real rather than against a stubbed method.
void main() {
  late HttpServer server;
  late String baseUrl;

  /// Path → (response body, status), filled per test.
  late Map<String, (Object body, int status)> routes;
  late List<HttpRequest> seen;
  late List<String> bodies;

  setUp(() async {
    routes = {};
    seen = [];
    bodies = [];
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    baseUrl = 'http://127.0.0.1:${server.port}';
    server.listen((request) async {
      seen.add(request);
      bodies.add(await utf8.decodeStream(request));
      final route = routes[request.uri.path];
      if (route == null) {
        request.response.statusCode = 404;
        await request.response.close();
        return;
      }
      request.response.statusCode = route.$2;
      request.response.headers.contentType = ContentType.json;
      final body = route.$1;
      request.response.write(body is String ? body : jsonEncode(body));
      await request.response.close();
    });
  });

  tearDown(() async {
    await server.close(force: true);
  });

  MediaServer signedIn() => MediaServer(
    id: 'srv1',
    kind: MediaServerKind.jellyfin,
    name: 'Home',
    url: baseUrl,
    userId: 'u1',
    userName: 'bob',
    token: 'tok',
  );

  JellyfinClient client() =>
      JellyfinClient(baseUrl: baseUrl, deviceId: 'dev-1', token: 'tok');

  test('sign-in reports the device and keeps the token it gets back', () async {
    routes['/System/Info/Public'] = (
      {'ServerName': 'Home', 'Version': '10.9.7', 'Id': 'srv1'},
      200,
    );
    routes['/Users/AuthenticateByName'] = (
      {
        'AccessToken': 'tok',
        'User': {'Id': 'u1', 'Name': 'bob'},
      },
      200,
    );

    final server = await JellyfinClient.signIn(
      url: '$baseUrl/',
      username: 'bob',
      password: 'hunter2',
      deviceId: 'dev-1',
    );

    expect(server.name, 'Home');
    expect(server.url, baseUrl, reason: 'the trailing slash is trimmed');
    expect(server.token, 'tok');
    expect(server.userId, 'u1');
    expect(server.userName, 'bob');

    final auth = seen.last.headers.value('authorization')!;
    expect(auth, contains('DeviceId="dev-1"'));
    expect(auth, contains('Client="Zangetsu"'));
    final sent = jsonDecode(bodies.last) as Map;
    expect(sent['Username'], 'bob');
    expect(sent['Pw'], 'hunter2');
  });

  test('a refused sign-in says so instead of failing silently', () async {
    routes['/System/Info/Public'] = ({'ServerName': 'Home', 'Id': 'srv1'}, 200);
    routes['/Users/AuthenticateByName'] = ({'error': 'nope'}, 401);

    await expectLater(
      JellyfinClient.signIn(
        url: baseUrl,
        username: 'bob',
        password: 'wrong',
        deviceId: 'dev-1',
      ),
      throwsA(
        isA<MediaServerException>().having(
          (e) => e.message,
          'message',
          contains('turned the sign-in down'),
        ),
      ),
    );
  });

  test('an address that is not a server is named as such', () async {
    routes['/System/Info/Public'] = ({'hello': 'world'}, 200);

    await expectLater(
      JellyfinClient.signIn(
        url: baseUrl,
        username: 'bob',
        password: 'x',
        deviceId: 'dev-1',
      ),
      throwsA(
        isA<MediaServerException>().having(
          (e) => e.message,
          'message',
          contains("isn't a Jellyfin server"),
        ),
      ),
    );
  });

  test('an unreachable host fails with the address in the message', () async {
    final dead = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final deadPort = dead.port;
    await dead.close(force: true);

    await expectLater(
      JellyfinClient.probe(url: 'http://127.0.0.1:$deadPort', deviceId: 'd'),
      throwsA(
        isA<MediaServerException>().having(
          (e) => e.message,
          'message',
          contains("Couldn't reach"),
        ),
      ),
    );
  });

  test('the token rides on every call once signed in', () async {
    routes['/Users/u1/Views'] = (
      {
        'Items': [
          {'Id': 'lib1', 'Name': 'Films', 'CollectionType': 'movies'},
          {'Id': 'lib2', 'Name': 'TV Shows', 'CollectionType': 'tvshows'},
          {'Id': 'lib3', 'Name': 'Music', 'CollectionType': 'music'},
        ],
      },
      200,
    );

    final libraries = await client().libraries(signedIn());

    expect(libraries.map((l) => l.name), ['Films', 'TV Shows', 'Music']);
    expect(libraries.map((l) => l.kind), [
      LibraryKind.movies,
      LibraryKind.shows,
      LibraryKind.music,
    ]);
    expect(libraries.first.wantsPosters, isTrue);
    expect(libraries.last.wantsPosters, isFalse);
    expect(seen.last.headers.value('authorization'), contains('Token="tok"'));
  });

  test('a library answers its films with what the cards need', () async {
    routes['/Users/u1/Items'] = (
      {
        'Items': [
          {
            'Id': 'm1',
            'Name': 'Arrival',
            'Type': 'Movie',
            'ProductionYear': 2016,
            'Overview': 'Linguist meets heptapods.',
            'RunTimeTicks': 69600000000,
            'ImageTags': {'Primary': 'tag1'},
            'UserData': {'Played': false, 'PlaybackPositionTicks': 6000000},
          },
        ],
      },
      200,
    );

    final items = await client().children(signedIn(), 'lib1');

    expect(items, hasLength(1));
    final film = items.single;
    expect(film.name, 'Arrival');
    expect(film.year, 2016);
    expect(film.runTime, const Duration(milliseconds: 6960000));
    expect(film.imageTag, 'tag1');
    expect(film.played, isFalse);
    expect(film.resumePosition, const Duration(milliseconds: 600));

    final query = seen.last.uri.queryParameters;
    expect(query['ParentId'], 'lib1');
    expect(query['IncludeItemTypes'], 'Movie,Series');
    expect(query['Recursive'], 'true');
  });

  test('a series answers its episodes in order', () async {
    routes['/Shows/s1/Episodes'] = (
      {
        'Items': [
          {
            'Id': 'e3',
            'Name': 'Three',
            'Type': 'Episode',
            'ParentIndexNumber': 1,
            'IndexNumber': 3,
          },
          {
            'Id': 'e2',
            'Name': 'Two',
            'Type': 'Episode',
            'ParentIndexNumber': 1,
            'IndexNumber': 2,
          },
          {
            'Id': 'e1',
            'Name': 'One',
            'Type': 'Episode',
            'ParentIndexNumber': 1,
            'IndexNumber': 1,
          },
        ],
      },
      200,
    );

    final episodes = await client().episodes(signedIn(), 's1');

    expect(episodes.map((e) => e.name), ['One', 'Two', 'Three']);
    expect(episodes.first.episodeCode, 'S01E01');
    expect(seen.last.uri.queryParameters['seasonId'], isNull);
  });

  test('continue watching keeps the position the server reported', () async {
    routes['/UserItems/Resume'] = (
      {
        'Items': [
          {
            'Id': 'e7',
            'Name': 'Seven',
            'Type': 'Episode',
            'SeriesName': 'Dark',
            'ParentIndexNumber': 2,
            'IndexNumber': 1,
            'UserData': {'PlaybackPositionTicks': 300000000},
          },
        ],
      },
      200,
    );

    final items = await client().resume(signedIn());

    expect(items.single.seriesName, 'Dark');
    expect(items.single.resumePosition, const Duration(seconds: 30));
    expect(seen.last.uri.queryParameters['userId'], 'u1');
  });

  test('an mp4 the server can serve as it is plays static', () async {
    routes['/Items/m2/PlaybackInfo'] = (
      {
        'MediaSources': [
          {'Id': 'ms2', 'Container': 'mp4', 'SupportsDirectPlay': true},
        ],
      },
      200,
    );

    final target = await client().playbackTarget(signedIn(), 'm2');

    expect(target.hls, isFalse);
    final url = Uri.parse(target.url);
    expect(url.path, '/Videos/m2/stream');
    expect(url.queryParameters['static'], 'true');
    expect(url.queryParameters['mediaSourceId'], 'ms2');
    expect(url.queryParameters['api_key'], 'tok');
    expect(target.headers['Authorization'], contains('Token="tok"'));
  });

  test('an mkv the player cannot read is transcoded to HLS', () async {
    routes['/Items/m1/PlaybackInfo'] = (
      {
        'MediaSources': [
          {'Id': 'ms1', 'Container': 'mkv', 'SupportsDirectPlay': true},
        ],
      },
      200,
    );

    final target = await client().playbackTarget(
      signedIn(),
      'm1',
      startAt: const Duration(minutes: 5),
    );

    expect(target.hls, isTrue);
    final url = Uri.parse(target.url);
    expect(url.path, '/Videos/m1/master.m3u8');
    expect(url.queryParameters['MediaSourceId'], 'ms1');
    expect(url.queryParameters['VideoCodec'], 'h264');
    expect(url.queryParameters['AudioCodec'], 'aac');
    expect(url.queryParameters['StartTimeTicks'], '3000000000');
  });

  test('a source the server will not direct-play is transcoded', () async {
    routes['/Items/m3/PlaybackInfo'] = (
      {
        'MediaSources': [
          {'Id': 'ms3', 'Container': 'mp4', 'SupportsDirectPlay': false},
        ],
      },
      200,
    );

    final target = await client().playbackTarget(signedIn(), 'm3');

    expect(target.hls, isTrue);
  });

  test('marking watched posts to the played-items path', () async {
    routes['/Users/u1/PlayedItems/m1'] = (<String, Object?>{}, 200);

    await client().setPlayed(signedIn(), 'm1', true);

    expect(seen.last.method, 'POST');
    expect(seen.last.uri.path, '/Users/u1/PlayedItems/m1');
  });

  test('search asks the server, with the term encoded', () async {
    routes['/Items'] = (
      {
        'Items': [
          {
            'Id': 'm1',
            'Name': 'Amélie',
            'Type': 'Movie',
            'ProductionYear': 2001,
            'UserData': {'Played': true},
          },
        ],
      },
      200,
    );

    final items = await client().search(signedIn(), 'Amélie & co');

    expect(seen.single.uri.path, '/Items');
    expect(seen.single.uri.queryParameters['searchTerm'], 'Amélie & co');
    expect(seen.single.uri.queryParameters['IncludeItemTypes'], 'Movie,Series');
    expect(seen.single.uri.queryParameters['userId'], 'u1');
    // Percent-encoded on the wire: neither the accent nor the ampersand is sent
    // raw, or the ampersand would split the query into a phantom parameter.
    expect(seen.single.uri.query, contains('searchTerm=Am%C3%A9lie'));
    expect(seen.single.uri.query, contains('%26'));
    expect(seen.single.uri.queryParameters.keys, isNot(contains(' co')));

    expect(items.single.name, 'Amélie');
    expect(items.single.year, 2001);
    expect(items.single.played, isTrue);
  });

  test('a blank search asks the server nothing', () async {
    final items = await client().search(signedIn(), '   ');

    expect(items, isEmpty);
    expect(seen, isEmpty);
  });

  test('seasons come back lowest first, numbered from IndexNumber', () async {
    routes['/Shows/s1/Seasons'] = (
      {
        'Items': [
          {'Id': 'se2', 'Name': 'Season 2', 'Type': 'Season', 'IndexNumber': 2},
          {'Id': 'se1', 'Name': 'Season 1', 'Type': 'Season', 'IndexNumber': 1},
        ],
      },
      200,
    );

    final seasons = await client().seasons(signedIn(), 's1');

    expect(seen.last.uri.path, '/Shows/s1/Seasons');
    expect(seen.last.uri.queryParameters['userId'], 'u1');
    expect([for (final season in seasons) season.id], ['se1', 'se2']);
    expect([for (final season in seasons) season.seasonNumber], [1, 2]);
    expect(seasons.first.name, 'Season 1');
  });
}
