// Knaben is asked by title, not by site: the scraper contract only carries a
// TMDB id, so the title is looked up first. This pins the seam (a title, once
// looked up, is what Knaben is searched with), the mapping of a hit into a
// picker row that the player can hand to the torrent engine, and the cap that
// keeps a season search from flooding the picker.

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:watch_app/core/models/video_source.dart';
import 'package:watch_app/core/scrapers_port/common.dart';
import 'package:watch_app/core/scrapers_port/port_adapter.dart';
import 'package:watch_app/core/scrapers_port/port_knaben.dart';

String _api(List<Map<String, Object?>> hits) =>
    jsonEncode({'hits': hits});

Map<String, Object?> _hit(String title, String hash, int seeders, int bytes) => {
  'title': title,
  'hash': hash,
  'bytes': bytes,
  'seeders': seeders,
  'categoryId': [3000000],
  'magnetUrl': 'magnet:?xt=urn:btih:$hash&tr=udp%3A%2F%2Ftracker.example%3A80',
};

void main() {
  late ({String title, int? year})? title;
  late List<Map<String, Object?>> askedBodies;

  setUp(() {
    title = (title: 'The Matrix', year: 1999);
    askedBodies = [];
    KnabenSource.titleLookup = (q) async =>
        q.isTv ? (title: 'Game of Thrones', year: 2011) : title;
  });

  tearDown(() {
    KnabenSource.titleLookup = KnabenSource.titleFor;
  });

  Future<List<VideoSource>> rowsFor(FilmQuery q, {String? body}) =>
      KnabenSource.scraper(
        q,
        post: (url, b) async {
          askedBodies.add(b);
          return (status: 200, body: body ?? _api(const []));
        },
        get: (url) async => (status: 500, body: ''),
      ).then((found) => videoSourcesFrom(found, 'Torrents'));

  test('the title from TMDB is what Knaben is searched for', () async {
    await rowsFor(const FilmQuery(tmdbId: 603, isTv: false));
    expect(askedBodies, hasLength(1));
    expect(askedBodies.single['query'], 'The Matrix 1999');
  });

  test('a hit becomes a row the player can seed', () async {
    final rows = await rowsFor(
      const FilmQuery(tmdbId: 603, isTv: false),
      body: _api([
        _hit('The.Matrix.1999.2160p.UHD.BluRay-GRP', 'a' * 40, 312, 32212254720),
      ]),
    );
    expect(rows, hasLength(1));
    final row = rows.single;
    expect(row.url, startsWith('magnet:?xt=urn:btih:${'a' * 40}'));
    expect(row.container, SourceContainer.torrent);
    expect(row.quality, '4K');
    expect(row.label, contains('312 seeds'));
    expect(row.label, contains('30.0 GB'));
    expect(row.label, contains('Torrents'));
  });

  test('an episode asks for its season and episode, not just the show', () async {
    await rowsFor(
      const FilmQuery(tmdbId: 1399, isTv: true, season: 1, episode: 3),
    );
    final queries = askedBodies.map((b) => b['query']).toList();
    expect(queries, containsAll(['Game of Thrones s01', 'Game of Thrones s01e03']));
  });

  test('the picker gets the best seeded few, not every release', () async {
    final rows = await rowsFor(
      const FilmQuery(tmdbId: 603, isTv: false),
      body: _api([
        for (var i = 0; i < 40; i++)
          _hit(
            'The.Matrix.1999.1080p.BluRay-GRP$i',
            '${i.toRadixString(16).padLeft(2, '0')}${'b' * 38}',
            1000 - i,
            1073741824,
          ),
      ]),
    );
    expect(rows, hasLength(KnabenSource.maxRows));
  });

  test('a title TMDB cannot name is not searched at all', () async {
    title = null;
    final rows = await rowsFor(const FilmQuery(tmdbId: 0, isTv: false));
    expect(rows, isEmpty);
    expect(askedBodies, isEmpty);
  });

  test('a size reads the way the rest of the picker writes one', () {
    expect(KnabenSource.formatBytes(900), '900 B');
    expect(KnabenSource.formatBytes(1536), '1.5 KB');
    expect(KnabenSource.formatBytes(1073741824), '1.0 GB');
  });

  test('the quality is the one in the release name', () {
    expect(KnabenSource.qualityOf('Show.S01.2160p.WEB-DL'), '4K');
    expect(KnabenSource.qualityOf('Show.S01.1080p.WEB-DL'), '1080p');
    expect(KnabenSource.qualityOf('Show.S01.WEB-DL'), 'Auto');
  });
}
