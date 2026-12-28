import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:watch_app/core/metadata/title_facts.dart';

/// Answers each TMDB path with a fixed body, and counts the asks so the
/// one-request-per-title promise is testable.
class _TmdbAdapter implements HttpClientAdapter {
  _TmdbAdapter(this.bodies);

  final Map<String, Map<String, Object?>> bodies;
  final asks = <String>[];

  @override
  Future<ResponseBody> fetch(RequestOptions o, _, _) async {
    final path = o.uri.path.replaceFirst('/3/', '');
    asks.add(path);
    final body = bodies[path];
    if (body == null) return ResponseBody.fromString('{}', 404);
    return ResponseBody.fromString(
      jsonEncode(body),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  late _TmdbAdapter adapter;

  setUp(() {
    adapter = _TmdbAdapter({
      'movie/603': {
        'id': 603,
        'original_language': 'en',
        'imdb_id': 'tt0133093',
        'vote_average': 8.2,
        'vote_count': 25000,
      },
      'tv/1399': {
        'id': 1399,
        'original_language': 'en',
        'external_ids': {'imdb_id': 'tt0944947'},
        'vote_average': 8.4,
        'vote_count': 22000,
      },
      'movie/9': {'id': 9},
    });
    final dio = Dio();
    dio.httpClientAdapter = adapter;
    GetIt.instance.registerSingleton<Dio>(dio);
    TitleFacts.reset();
  });

  tearDown(() async {
    await GetIt.instance.reset();
  });

  test('a film keeps its IMDb id at the top, a show in external_ids', () async {
    expect(await TitleFacts.imdbId(603, isTv: false), 'tt0133093');
    expect(await TitleFacts.imdbId(1399, isTv: true), 'tt0944947');
  });

  test('the language is TMDB original_language', () async {
    expect(await TitleFacts.language(603, isTv: false), 'en');
  });

  test('a title with neither field answers null rather than throwing', () async {
    expect(await TitleFacts.language(9, isTv: false), isNull);
    expect(await TitleFacts.imdbId(9, isTv: false), isNull);
    expect(await TitleFacts.rating(9, isTv: false), isNull);
  });

  test('the rating keeps its vote count', () async {
    expect(await TitleFacts.rating(603, isTv: false), (8.2, 25000));
  });

  test('one request per title, however many fields are asked for', () async {
    await TitleFacts.language(603, isTv: false);
    await TitleFacts.imdbId(603, isTv: false);
    await TitleFacts.rating(603, isTv: false);
    expect(adapter.asks, ['movie/603']);
  });

  test('a film and a show with the same number do not share a cache entry', () async {
    await TitleFacts.language(603, isTv: false);
    await TitleFacts.language(603, isTv: true);
    expect(adapter.asks, ['movie/603', 'tv/603']);
  });

  test('a failed ask is not kept, so the next one tries again', () async {
    expect(await TitleFacts.language(404, isTv: false), isNull);
    expect(adapter.asks, ['movie/404']);
    expect(await TitleFacts.language(404, isTv: false), isNull);
    expect(adapter.asks, ['movie/404', 'movie/404']);
  });
}
