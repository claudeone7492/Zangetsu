import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:watch_app/core/torrent/knaben.dart';

const _hash = 'a1b2c3d4e5f60718293a4b5c6d7e8f9012345678';

String _apiBody(List<Map<String, Object?>> hits) => jsonEncode({'hits': hits});

String _htmlPage(List<(String name, String mag, String size, int seeders, String cat)> rows) {
  final body = StringBuffer('<table><tbody>');
  for (final r in rows) {
    body.write('''
<tr>
  <td>${r.$5}</td><td>x</td><td>${r.$3}</td><td>x</td><td>${r.$4}</td><td>x</td>
  <td><div class="text-wrap w-100"><a>${r.$1}</a></div>
      <a href="${r.$2}">magnet</a></td>
</tr>''');
  }
  body.write('</tbody></table>');
  return body.toString();
}

void main() {
  group('parseApi', () {
    test('a hit keeps its name, size, seeders and trackers', () {
      final hits = Knaben.parseApi(
        _apiBody([
          {
            'title': 'The Matrix 1999 1080p BluRay x264',
            'hash': _hash,
            'bytes': 8_000_000_000,
            'seeders': 42,
            'categoryId': [2000000],
            'magnetUrl': 'magnet:?xt=urn:btih:$_hash&tr=udp%3A%2F%2Ftracker.test%3A80',
          },
        ]),
      );
      expect(hits, hasLength(1));
      final h = hits.single;
      expect(h.name, 'The Matrix 1999 1080p BluRay x264');
      expect(h.infoHash, _hash);
      expect(h.bytes, 8_000_000_000);
      expect(h.seeders, 42);
      expect(h.trackers, ['udp://tracker.test:80']);
    });

    test('a hit with no hash at all is left out', () {
      final hits = Knaben.parseApi(
        _apiBody([
          {'title': 'Only a .torrent file', 'hash': '', 'magnetUrl': ''},
        ]),
      );
      expect(hits, isEmpty);
    });

    test('a hit from another category group is left out', () {
      final hits = Knaben.parseApi(
        _apiBody([
          {
            'title': 'An album',
            'hash': _hash,
            'categoryId': [1000000], // audio
          },
        ]),
      );
      expect(hits, isEmpty);
    });

    test('a base32 hash in the magnet is converted to hex', () {
      final hits = Knaben.parseApi(
        _apiBody([
          {
            'title': 'Show S01E01',
            'magnetUrl': 'magnet:?xt=urn:btih:AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA',
          },
        ]),
      );
      expect(hits.single.infoHash, '0' * 40);
    });
  });

  group('parseHtml', () {
    test('a video row is read, and a music row is not', () {
      final page = _htmlPage([
        ('Film 2020 1080p', 'magnet:?xt=urn:btih:$_hash', '1.5 GB', 12, 'Movies'),
        ('Album', 'magnet:?xt=urn:btih:$_hash', '90 MB', 3, 'Music'),
      ]);
      final hits = Knaben.parseHtml(page);
      expect(hits, hasLength(1));
      expect(hits.single.name, 'Film 2020 1080p');
      expect(hits.single.seeders, 12);
      expect(hits.single.bytes, 1_500_000_000);
    });
  });

  group('filter', () {
    KnabenHit hit(String name, {int seeders = 0}) =>
        KnabenHit(name: name, infoHash: _hash, seeders: seeders);

    test('a film keeps only torrents that parse to its own title and year', () {
      final out = Knaben.filter(
        [
          hit('The Matrix 1999 1080p BluRay'),
          hit('The Matrix Reloaded 2003 1080p'),
          hit('The Matrix 2020 1080p'),
        ],
        title: 'The Matrix',
        series: false,
        year: 1999,
      );
      expect(out.map((h) => h.name), ['The Matrix 1999 1080p BluRay']);
    });

    test('an episode keeps its episode and its season packs, not other episodes', () {
      final out = Knaben.filter(
        [
          hit('Severance S02E03 1080p'),
          hit('Severance S02E04 1080p'),
          hit('Severance S02 COMPLETE 1080p'),
          hit('Severance S01E03 1080p'),
        ],
        title: 'Severance',
        series: true,
        season: 2,
        episode: 3,
      );
      expect(out.map((h) => h.name), [
        'Severance S02E03 1080p',
        'Severance S02 COMPLETE 1080p',
      ]);
      expect(out.map((h) => h.pack), [false, true]);
    });

    test('an episode inside a range counts as that episode', () {
      final out = Knaben.filter(
        [hit('Show S01E01-E04 720p')],
        title: 'Show',
        series: true,
        season: 1,
        episode: 3,
      );
      expect(out.single.pack, isTrue);
    });

    test('best seeded first', () {
      final out = Knaben.filter(
        [
          hit('Show S01E01 1080p', seeders: 2),
          hit('Show S01E01 720p', seeders: 30),
        ],
        title: 'Show',
        series: true,
        season: 1,
        episode: 1,
      );
      expect(out.first.seeders, 30);
    });
  });

  group('search', () {
    test('queries the season and the episode, and de-duplicates by hash', () async {
      final asked = <String>[];
      final out = await Knaben.search(
        title: 'Severance',
        series: true,
        season: 2,
        episode: 3,
        post: (url, body) async {
          asked.add('${body['query']}');
          return (
            status: 200,
            body: _apiBody([
              {
                'title': 'Severance S02E03 1080p',
                'hash': _hash,
                'seeders': 5,
                'categoryId': [2000000],
              },
            ]),
          );
        },
        get: (url) async => (status: 500, body: ''),
      );
      expect(asked, ['Severance s02', 'Severance s02e03']);
      expect(out, hasLength(1));
    });

    test('falls back to the search page when the API answers nothing useful', () async {
      final page = _htmlPage([
        ('Film 2020 1080p', 'magnet:?xt=urn:btih:$_hash', '1 GB', 4, 'Movies'),
      ]);
      final out = await Knaben.search(
        title: 'Film',
        series: false,
        year: 2020,
        post: (url, body) async => (status: 500, body: ''),
        get: (url) async => (status: 200, body: page),
      );
      expect(out.single.name, 'Film 2020 1080p');
    });

    test('an empty title asks nothing', () async {
      var calls = 0;
      final out = await Knaben.search(
        title: '   ',
        series: false,
        post: (url, body) async {
          calls++;
          return (status: 200, body: '{}');
        },
        get: (url) async {
          calls++;
          return (status: 200, body: '');
        },
      );
      expect(out, isEmpty);
      expect(calls, 0);
    });
  });

  test('a hit builds a magnet with its trackers', () {
    final h = KnabenHit(
      name: 'A B',
      infoHash: _hash,
      trackers: ['udp://t.test:80'],
    );
    expect(
      h.magnet(),
      'magnet:?xt=urn:btih:$_hash&dn=A%20B&tr=udp%3A%2F%2Ftracker.test%3A80'
          .replaceAll('tracker.test', 't.test'),
    );
  });
}
