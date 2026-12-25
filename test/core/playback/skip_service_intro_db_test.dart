import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:watch_app/core/playback/skip_service.dart';

/// Answers each of the three hosts the service talks to, so the merge runs
/// through the real request/parse path.
class _HostAdapter implements HttpClientAdapter {
  _HostAdapter(this.routes);
  final Map<String, ResponseBody Function(RequestOptions)> routes;
  final seen = <RequestOptions>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    seen.add(options);
    for (final entry in routes.entries) {
      if (options.uri.toString().contains(entry.key)) {
        return entry.value(options);
      }
    }
    return ResponseBody.fromString('{}', 404);
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody _json(Object body) => ResponseBody.fromString(
  jsonEncode(body),
  200,
  headers: {
    Headers.contentTypeHeader: [Headers.jsonContentType],
  },
);

void main() {
  group('parseIntroDb', () {
    test('maps a TV payload onto op/recap/ed intervals', () {
      final intervals = SkipService.parseIntroDb({
        'tvdb_id': 81189,
        'type': 'tv',
        'intro': [
          {'start_ms': 228643, 'end_ms': 246648},
        ],
        'recap': [
          {'start_ms': 15000, 'end_ms': 60000},
        ],
        'credits': [
          {'start_ms': 3433060, 'end_ms': null},
        ],
      }, const Duration(minutes: 58));

      expect(intervals.map((i) => i.type), ['recap', 'op', 'ed']);
      expect(intervals[1].start, const Duration(milliseconds: 228643));
      // A null end_ms means "credits run to the end of the episode".
      expect(intervals.last.end, const Duration(minutes: 58));
    });

    test('a null start_ms means the segment opens the video', () {
      final intervals = SkipService.parseIntroDb({
        'type': 'movie',
        'intro': [
          {'start_ms': null, 'end_ms': 40000},
        ],
      }, const Duration(minutes: 129));

      expect(intervals, hasLength(1));
      expect(intervals.single.start, Duration.zero);
      expect(intervals.single.end, const Duration(seconds: 40));
    });

    test('drops segments that end before they start', () {
      final intervals = SkipService.parseIntroDb({
        'intro': [
          {'start_ms': 5000, 'end_ms': 5000},
        ],
      }, const Duration(minutes: 1));
      expect(intervals, isEmpty);
    });
  });

  test('skipLabel names the preview segment', () {
    expect(skipLabel('preview'), 'Skip Preview');
    expect(skipLabel('op'), 'Skip Opening');
    expect(skipLabel('ed'), 'Skip Ending');
    expect(skipLabel('recap'), 'Skip Recap');
  });

  test(
    'skipTimes merges AniSkip with TheIntroDB, one interval per stretch',
    () async {
      final adapter = _HostAdapter({
        'graphql.anilist.co': (_) => _json({
          'data': {
            'Media': {'idMal': 16498},
          },
        }),
        'api.aniskip.com': (_) => _json({
          'found': true,
          'results': [
            {
              'skipType': 'op',
              'interval': {'startTime': 10.0, 'endTime': 100.0},
            },
            {
              'skipType': 'ed',
              'interval': {'startTime': 1300.0, 'endTime': 1380.0},
            },
          ],
        }),
        'api.theintrodb.org': (_) => _json({
          // Same opening (a second or two off) plus an ending IntroDB only
          // knows about as credits.
          'intro': [
            {'start_ms': 12000, 'end_ms': 99000},
          ],
          'credits': [
            {'start_ms': 1298000, 'end_ms': null},
          ],
        }),
      });
      final dio = Dio()..httpClientAdapter = adapter;
      final service = SkipService(dio);

      final intervals = await service.skipTimes(
        title: 'Attack on Titan',
        episode: 1,
        duration: const Duration(minutes: 24),
        tmdbId: 1429,
        season: 1,
      );

      expect(intervals.where((i) => i.type == 'op'), hasLength(1));
      expect(intervals.where((i) => i.type == 'ed'), hasLength(1));
      // AniSkip's own timing wins for both overlapping stretches, so the
      // ending keeps its 23:00 stop instead of running to the episode's end.
      expect(intervals.first.start, const Duration(seconds: 10));
      expect(intervals.last.end, const Duration(minutes: 23));
      expect(
        adapter.seen.map((o) => o.uri.host),
        containsAll([
          'graphql.anilist.co',
          'api.aniskip.com',
          'api.theintrodb.org',
        ]),
      );
    },
  );

  test('skipTimes never calls TheIntroDB without a tmdbId', () async {
    final adapter = _HostAdapter({
      'graphql.anilist.co': (_) => _json({
        'data': {
          'Media': {'idMal': 16498},
        },
      }),
      'api.aniskip.com': (_) => _json({'found': false}),
      'api.theintrodb.org': (_) => _json({
        'intro': [
          {'start_ms': 0, 'end_ms': 30000},
        ],
      }),
    });
    final dio = Dio()..httpClientAdapter = adapter;

    final intervals = await SkipService(dio).skipTimes(
      title: 'Attack on Titan',
      episode: 1,
      duration: const Duration(minutes: 24),
    );

    expect(intervals, isEmpty);
    expect(
      adapter.seen.map((o) => o.uri.host),
      isNot(contains('api.theintrodb.org')),
    );
  });

  test('an IntroDB outage leaves the AniSkip intervals intact', () async {
    final adapter = _HostAdapter({
      'graphql.anilist.co': (_) => _json({
        'data': {
          'Media': {'idMal': 16498},
        },
      }),
      'api.aniskip.com': (_) => _json({
        'found': true,
        'results': [
          {
            'skipType': 'op',
            'interval': {'startTime': 10.0, 'endTime': 100.0},
          },
        ],
      }),
      'api.theintrodb.org': (_) => ResponseBody.fromString('down', 503),
    });
    final dio = Dio()..httpClientAdapter = adapter;

    final intervals = await SkipService(dio).skipTimes(
      title: 'Attack on Titan',
      episode: 1,
      duration: const Duration(minutes: 24),
      tmdbId: 1429,
      season: 1,
    );

    expect(intervals, hasLength(1));
    expect(intervals.single.type, 'op');
  });
}
