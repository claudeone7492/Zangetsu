import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:watch_app/core/media_server/jellyfin_client.dart';
import 'package:watch_app/core/media_server/media_server_models.dart';
import 'package:watch_app/core/media_server/media_server_progress.dart';

/// What the player tells the server about playback, checked against a socket on
/// loopback: the paths, bodies and headers are the ones a real Jellyfin sees, so
/// Continue watching and the played flags move in its own apps too.
void main() {
  late HttpServer server;
  late String baseUrl;
  late List<HttpRequest> seen;
  late List<String> bodies;
  late Set<String> failing;
  late DateTime clock;

  setUp(() async {
    seen = [];
    bodies = [];
    failing = {};
    clock = DateTime(2026, 12, 26, 12);
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    baseUrl = 'http://127.0.0.1:${server.port}';
    server.listen((request) async {
      seen.add(request);
      bodies.add(await utf8.decodeStream(request));
      final status = failing.contains(request.uri.path) ? 500 : 200;
      request.response.statusCode = status;
      await request.response.close();
    });
  });

  tearDown(() async {
    await server.close(force: true);
  });

  MediaServer home() => MediaServer(
    id: 'srv1',
    kind: MediaServerKind.jellyfin,
    name: 'Home',
    url: baseUrl,
    userId: 'u1',
    userName: 'bob',
    token: 'tok',
  );

  MediaItem film({Duration? runTime = const Duration(minutes: 100)}) =>
      MediaItem(id: 'm1', name: 'Arrival', type: 'Movie', runTime: runTime);

  MediaServerProgress seam({MediaItem? item}) => MediaServerProgress(
    server: home(),
    item: item ?? film(),
    client: JellyfinClient(baseUrl: baseUrl, deviceId: 'dev-1', token: 'tok'),
    mediaSourceId: 'ms1',
    now: () => clock,
  );

  List<String> calls() => [for (final r in seen) '${r.method} ${r.uri.path}'];

  test('starting a film opens a session the server can follow', () async {
    await seam().started(position: const Duration(seconds: 30));

    expect(seen.single.method, 'POST');
    expect(seen.single.uri.path, '/Sessions/Playing');
    expect(seen.single.headers.value('authorization'), contains('Token="tok"'));
    final body = jsonDecode(bodies.single) as Map<String, Object?>;
    expect(body['ItemId'], 'm1');
    expect(body['PositionTicks'], 300000000);
    expect(body['MediaSourceId'], 'ms1');
  });

  test('ticks before playback started are dropped', () async {
    await seam().update(const Duration(seconds: 3));

    expect(seen, isEmpty);
  });

  test('position ticks reach the server once every ten seconds', () async {
    final progress = seam();
    await progress.started();
    expect(seen, hasLength(1));

    for (var second = 1; second < 10; second++) {
      clock = clock.add(const Duration(seconds: 1));
      await progress.update(Duration(seconds: second));
    }
    expect(
      seen,
      hasLength(1),
      reason: 'nine ticks inside the interval, none of them due',
    );

    clock = clock.add(const Duration(seconds: 1));
    await progress.update(const Duration(seconds: 10));

    expect(seen, hasLength(2));
    expect(seen.last.uri.path, '/Sessions/Playing/Progress');
    final body = jsonDecode(bodies.last) as Map<String, Object?>;
    expect(body['ItemId'], 'm1');
    expect(body['PositionTicks'], 100000000);
  });

  test('pausing records the pause without closing the session', () async {
    final progress = seam();
    await progress.started();
    clock = clock.add(const Duration(seconds: 4));
    await progress.paused(const Duration(minutes: 2));

    expect(seen.last.uri.path, '/Sessions/Playing/Progress');
    final body = jsonDecode(bodies.last) as Map<String, Object?>;
    expect(body['IsPaused'], isTrue);
    expect(body['PositionTicks'], 1200000000);
  });

  test('stopping closes the session where playback ended', () async {
    final progress = seam();
    await progress.started();
    final watched = await progress.stopped(
      position: const Duration(minutes: 5),
    );

    expect(seen.last.uri.path, '/Sessions/Playing/Stopped');
    final body = jsonDecode(bodies.last) as Map<String, Object?>;
    expect(body['PositionTicks'], 3000000000);
    expect(body['Failed'], isFalse);
    expect(watched, isFalse);
  });

  test('stopping near the end marks the film watched', () async {
    final progress = seam();
    await progress.started();

    final watched = await progress.stopped(
      position: const Duration(minutes: 95),
    );

    expect(watched, isTrue);
    expect(calls(), [
      'POST /Sessions/Playing',
      'POST /Sessions/Playing/Stopped',
      'POST /Users/u1/PlayedItems/m1',
    ]);
  });

  test('stopping early leaves the film in Continue watching', () async {
    final progress = seam();
    await progress.started();

    final watched = await progress.stopped(
      position: const Duration(minutes: 12),
    );

    expect(watched, isFalse);
    expect(calls(), isNot(contains('POST /Users/u1/PlayedItems/m1')));
  });

  test('an item with no runtime is never assumed watched', () async {
    final progress = seam(item: film(runTime: null));
    await progress.started();

    final watched = await progress.stopped(position: const Duration(hours: 10));

    expect(watched, isFalse);
    expect(calls(), isNot(contains('POST /Users/u1/PlayedItems/m1')));
  });

  test('a stop is reported once however often the player asks', () async {
    final progress = seam();
    await progress.started();

    expect(
      await progress.stopped(position: const Duration(minutes: 95)),
      isTrue,
    );
    expect(
      await progress.stopped(position: const Duration(minutes: 95)),
      isTrue,
    );

    expect(
      calls().where((c) => c.endsWith('/Sessions/Playing/Stopped')),
      hasLength(1),
    );
    expect(calls().where((c) => c.endsWith('/PlayedItems/m1')), hasLength(1));
  });

  test('unwatching deletes the played flag', () async {
    await seam().markWatched(false);

    expect(seen.single.method, 'DELETE');
    expect(seen.single.uri.path, '/Users/u1/PlayedItems/m1');
  });

  test('a server that goes away mid-film does not stop playback', () async {
    final progress = seam();
    await progress.started();
    await server.close(force: true);

    clock = clock.add(const Duration(seconds: 30));
    await progress.update(const Duration(seconds: 30));
    await progress.paused(const Duration(seconds: 30));
    final watched = await progress.stopped(
      position: const Duration(minutes: 95),
    );

    expect(
      watched,
      isTrue,
      reason: "the decision is the player's, not the network's",
    );
    expect(progress.lastError, contains("Couldn't reach"));
  });

  test(
    'a refused report keeps playing and says what the server said',
    () async {
      failing.add('/Sessions/Playing');
      final progress = seam();

      await progress.started();

      expect(progress.lastError, contains('answered 500'));
      expect(seen.single.uri.path, '/Sessions/Playing');
    },
  );
}
