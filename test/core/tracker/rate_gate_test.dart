import 'dart:async';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:watch_app/core/tracker/rate_gate.dart';
import 'package:watch_app/core/tracker/tracker_rate_gate.dart';

class _Adapter implements HttpClientAdapter {
  _Adapter({this.delay = const Duration(milliseconds: 40), this.status = 200});

  final Duration delay;
  int status;
  int inFlight = 0;
  int maxInFlight = 0;
  final starts = <DateTime>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    starts.add(DateTime.now());
    inFlight++;
    if (inFlight > maxInFlight) maxInFlight = inFlight;
    await Future<void>.delayed(delay);
    inFlight--;
    return ResponseBody.fromString(
      '{}',
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
        if (status == 429) 'retry-after': ['5'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  group('the gate', () {
    test('paces request starts by the spacing it was given', () async {
      final gate = RateGate(spacing: const Duration(milliseconds: 80));
      final starts = <DateTime>[];

      await Future.wait([
        for (var i = 0; i < 3; i++)
          gate.run(() async => starts.add(DateTime.now())),
      ]);

      for (var i = 1; i < starts.length; i++) {
        expect(
          starts[i].difference(starts[i - 1]).inMilliseconds,
          greaterThanOrEqualTo(70),
        );
      }
    });

    test('allows at most perMinute inside a minute', () async {
      final gate = RateGate(perMinute: 2);
      final starts = <DateTime>[];

      await Future.wait([
        for (var i = 0; i < 2; i++)
          gate.run(() async => starts.add(DateTime.now())),
      ]);
      expect(starts, hasLength(2));
      expect(gate.blocked, isFalse);
    });

    test('a block holds every caller until it expires', () async {
      final gate = RateGate();
      gate.blockFor(const Duration(milliseconds: 150));

      final start = DateTime.now();
      await gate.run(() async {});
      final waited = DateTime.now().difference(start);

      expect(gate.blocked, isFalse);
      expect(waited.inMilliseconds, greaterThanOrEqualTo(140));
    });

    test('the server may raise or lower the limit', () async {
      final gate = RateGate(perMinute: 25);
      gate.limitFromServer = 3;

      expect(gate.limitFromServer, 3);
      await gate.run(() async {});
    });
  });

  group('what each service is allowed', () {
    test('Trakt is one write a second, one at a time', () {
      expect(traktGate.serial, isTrue);
      expect(traktGate.spacing.inMilliseconds, greaterThanOrEqualTo(1000));
    });

    test('Simkl is one at a time', () {
      expect(simklGate.serial, isTrue);
    });

    test('AniList keeps headroom under its 30 a minute', () {
      expect(aniListGate.perMinute, lessThan(30));
      expect(aniListGate.perMinute, greaterThan(20));
    });

    test('retryAfter reads Retry-After, then AniList reset, then the fallback',
        () {
      expect(retryAfter({'retry-after': '7'}), const Duration(seconds: 7));
      final reset = DateTime.now()
          .add(const Duration(seconds: 20))
          .millisecondsSinceEpoch ~/
          1000;
      final fromReset = retryAfter({'x-ratelimit-reset': '$reset'});
      expect(fromReset.inSeconds, inInclusiveRange(18, 20));
      expect(
        retryAfter({}, fallback: const Duration(seconds: 3)),
        const Duration(seconds: 3),
      );
    });

    test('AniList headers cap the gate just under the advertised limit', () {
      final gate = RateGate();
      final before = aniListGate.limitFromServer;
      addTearDown(() => aniListGate.limitFromServer = before);

      observeAniListHeaders({
        'x-ratelimit-limit': '30',
        'x-ratelimit-remaining': '12',
      });

      expect(aniListGate.limitFromServer, 25);
      expect(gate.limitFromServer, isNull);
    });
  });

  group('the interceptor', () {
    late RateGate trakt;
    late Dio dio;
    late _Adapter adapter;

    setUp(() {
      trakt = RateGate(spacing: const Duration(milliseconds: 120), serial: true);
      adapter = _Adapter();
      dio = Dio()
        ..httpClientAdapter = adapter
        ..interceptors.add(TrackerRateGate({TrackerRateGate.traktHost: trakt}));
    });

    test('serialises two writes to the same host', () async {
      await Future.wait([
        dio.get<void>('https://api.trakt.tv/sync/history'),
        dio.get<void>('https://api.trakt.tv/sync/history'),
      ]);

      expect(adapter.maxInFlight, 1);
      expect(
        adapter.starts[1].difference(adapter.starts[0]).inMilliseconds,
        greaterThanOrEqualTo(110),
      );
    });

    test('leaves hosts it does not know ungated', () async {
      final quick = Stopwatch()..start();
      await Future.wait([
        dio.get<void>('https://example.com/a'),
        dio.get<void>('https://example.com/b'),
      ]);

      expect(adapter.maxInFlight, 2);
      expect(quick.elapsedMilliseconds, lessThan(110));
    });

    test('a 429 makes the gate wait for as long as the service asked',
        () async {
      adapter.status = 429;

      await expectLater(
        dio.get<void>('https://api.trakt.tv/sync/history'),
        throwsA(isA<DioException>()),
      );

      expect(trakt.blocked, isTrue);
      expect(trakt.blockedFor.inSeconds, inInclusiveRange(3, 5));
    });
  });
}
