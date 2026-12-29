import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:watch_app/features/watch_together/party_backend.dart';
import 'package:watch_app/features/watch_together/watch_together_controller.dart';

/// Answers whatever status it is told to, and records the request so the test
/// can assert the headers the app would really send.
class _Answer implements HttpClientAdapter {
  _Answer(this.status, {this.throws = false});

  final int status;
  final bool throws;
  final List<RequestOptions> seen = [];

  @override
  Future<ResponseBody> fetch(RequestOptions o, _, _) async {
    seen.add(o);
    if (throws) throw StateError('no route to host');
    return ResponseBody.fromString(
      status == 200 ? '[]' : '{"message":"nope"}',
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

Dio _dio(HttpClientAdapter adapter) => Dio()..httpClientAdapter = adapter;

void main() {
  tearDown(() => WatchTogetherController.configure(backend: false));

  test('an empty array means the table answered, so rooms are on', () async {
    final adapter = _Answer(200);
    final ok = await const PartyBackend().roomsAvailable(
      url: 'https://project.supabase.co',
      token: 'anon',
      dio: _dio(adapter),
    );
    expect(ok, isTrue);
    expect(
      adapter.seen.single.uri.path,
      '/rest/v1/watch_rooms',
      reason: 'PostgREST path, not a Supabase SDK call',
    );
    expect(adapter.seen.single.queryParameters, {'select': 'code', 'limit': 1});
    expect(adapter.seen.single.headers['apikey'], 'anon');
    expect(adapter.seen.single.headers['Authorization'], 'Bearer anon');
  });

  test('a project without the migration is not a project with rooms', () async {
    // PostgREST answers 404 when the relation does not exist; the lobby must
    // say so rather than offering two buttons that fail on tap.
    expect(
      await const PartyBackend().roomsAvailable(
        url: 'https://project.supabase.co',
        token: 'anon',
        dio: _dio(_Answer(404)),
      ),
      isFalse,
    );
  });

  test('a token RLS will not honour is not rooms either', () async {
    for (final status in [401, 403, 500, 503]) {
      expect(
        await const PartyBackend().roomsAvailable(
          url: 'https://project.supabase.co',
          token: 'anon',
          dio: _dio(_Answer(status)),
        ),
        isFalse,
        reason: 'HTTP $status',
      );
    }
  });

  test('a dead host is a launch without rooms, not a crash', () async {
    expect(
      await const PartyBackend().roomsAvailable(
        url: 'https://eogwzrlfoercfwcfwlmv.supabase.co',
        token: 'anon',
        dio: _dio(_Answer(200, throws: true)),
      ),
      isFalse,
    );
  });

  test('a trailing slash in the project URL does not double the path', () async {
    final adapter = _Answer(200);
    await const PartyBackend().roomsAvailable(
      url: 'https://project.supabase.co/',
      token: 'anon',
      dio: _dio(adapter),
    );
    expect(adapter.seen.single.uri.toString(), isNot(contains('//rest')));
    expect(adapter.seen.single.uri.path, '/rest/v1/watch_rooms');
  });

  test('configure hands the answer to the controller, once', () async {
    var notifies = 0;
    void listen() => notifies++;
    WatchTogetherController.enabled.addListener(listen);
    addTearDown(() => WatchTogetherController.enabled.removeListener(listen));

    final ok = await const PartyBackend().configure(
      url: 'https://project.supabase.co',
      token: 'anon',
      dio: _dio(_Answer(200)),
    );
    expect(ok, isTrue);
    expect(WatchTogetherController.isEnabled, isTrue);
    expect(notifies, 1);

    // Probing again with the same answer must not churn every party surface.
    await const PartyBackend().configure(
      url: 'https://project.supabase.co',
      token: 'anon',
      dio: _dio(_Answer(200)),
    );
    expect(notifies, 1);
  });
}
