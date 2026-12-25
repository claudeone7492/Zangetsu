@Tags(['live'])
library;

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:watch_app/core/playback/skip_service.dart';

/// TheIntroDB is keyless, so the port is checked against real payloads for a
/// well-known episode (Breaking Bad S1E1) and film (The Matrix).
///
/// Run with `flutter test test/live --run-skipped`.
void main() {
  Future<Map<String, dynamic>> fetch(Map<String, String> q) async {
    final uri = Uri.https('api.theintrodb.org', '/v4/media', q);
    final res = await http.get(
      uri,
      headers: const {'Accept': 'application/json'},
    );
    expect(res.statusCode, 200);
    return jsonDecode(res.body) as Map<String, dynamic>;
  }

  test('Breaking Bad S1E1 carries an intro and end credits', () async {
    final body = await fetch({
      'tmdb_id': '1396',
      'season': '1',
      'episode': '1',
    });
    final intervals = SkipService.parseIntroDb(
      body,
      const Duration(minutes: 58),
    );

    expect(intervals, isNotEmpty);
    expect(intervals.any((i) => i.type == 'op'), isTrue);
    expect(intervals.any((i) => i.type == 'ed'), isTrue);
    for (final iv in intervals) {
      expect(iv.end, greaterThan(iv.start));
    }
  });

  test('a film payload opens at 0:00 and runs to its runtime', () async {
    final body = await fetch({'tmdb_id': '603'});
    final intervals = SkipService.parseIntroDb(
      body,
      const Duration(minutes: 136),
    );

    expect(intervals, isNotEmpty);
    expect(intervals.first.start, Duration.zero);
    expect(intervals.last.end, const Duration(minutes: 136));
  });
}
