@Tags(['live'])
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:watch_app/core/scrapers_port/anime/anime_meta.dart';
import 'package:watch_app/core/scrapers_port/anime/anime_sources.dart';
import 'package:watch_app/core/scrapers_port/common.dart';
import 'package:watch_app/core/scrapers_port/port_film_source.dart';

/// Decides what belongs in `verifiedSources` / `verifiedAnimeServers`.
///
/// Skipped by default (`live` tag): it hits every provider for real. Run it on
/// purpose when re-checking:
///
///   flutter test --tags live test/live/ported_sources_audit_test.dart
///
/// Three shapes of film title, so a blank answer means the source is down
/// rather than simply not carrying one film.
const _filmProbes = <String, FilmQuery>{
  'matrix': FilmQuery(tmdbId: 603, isTv: false),
  'dune2': FilmQuery(tmdbId: 693134, isTv: false),
  'got': FilmQuery(tmdbId: 1399, isTv: true, season: 1, episode: 1),
};

const _animeProbes = <String, int>{'frieren': 154587, 'yourname': 21519};

void main() {
  test('which film sources answer', () async {
    for (final s in allPortedFilmSources) {
      final scraper = s.scraper;
      if (scraper == null) continue;
      final probes = [
        for (final e in _filmProbes.entries)
          if (!(s.filmsOnly && e.value.isTv) &&
              !(s.showsOnly && !e.value.isTv))
            e,
      ];
      final parts = await Future.wait([
        for (final e in probes)
          scraper(e.value)
              .timeout(const Duration(seconds: 20))
              .then((r) => '${e.key}=${r.length}')
              .catchError((Object _) => '${e.key}=FAIL'),
      ]);
      // ignore: avoid_print
      print('SOURCE ${s.id} ${parts.join(' ')}');
    }
  }, timeout: const Timeout(Duration(minutes: 30)));

  test('which anime servers answer', () async {
    final animes = {
      for (final e in _animeProbes.entries)
        e.key: await AniList.details(e.value),
    };
    for (final s in animeServers) {
      final parts = await Future.wait([
        for (final e in animes.entries)
          s
              .fetch(e.value, 1)
              .timeout(const Duration(seconds: 20))
              .then((r) => '${e.key}=${r == null ? 0 : 1}')
              .catchError((Object _) => '${e.key}=FAIL'),
      ]);
      // ignore: avoid_print
      print('SERVER ${s.name} ${parts.join(' ')}');
    }
  }, timeout: const Timeout(Duration(minutes: 30)));
}
