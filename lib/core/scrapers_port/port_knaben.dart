import 'dart:io';

import 'package:flutter/foundation.dart' show debugPrint, visibleForTesting;
import 'package:get_it/get_it.dart';

import '../debrid/debrid_prefs.dart';
import '../debrid/debrid_provider.dart';
import '../torrent/knaben.dart';
import '../torrent/torrent_prefs.dart';
import 'common.dart';
import 'port_film_source.dart';
import 'port_tmdb.dart';

/// Knaben as a playable source: the public torrent index asked for the title
/// that is opening, its hits handed to the picker as magnets.
///
/// The app already plays magnets (`PlayableTorrent`: debrid first, then the
/// built-in engine), so a row here needs nothing new downstream — it opens the
/// same way a Stremio torrent stream does. What the index cannot do is answer
/// for a title it doesn't know, so the title and year come from TMDB by id.
///
/// Only offered where a magnet can actually be played: the built-in engine is
/// Android-only, and a TorrServer named in Settings reaches every platform.
class KnabenSource {
  KnabenSource._();

  static const String id = 'knaben';

  /// How many rows one title may add. A season pack search returns dozens of
  /// near-identical releases and the picker is a list, not a browser.
  static const int maxRows = 15;

  /// Whether this title could be played at all: the built-in engine (Android),
  /// a TorrServer named in Settings, or a debrid service turned on.
  static bool get ready {
    if (Platform.isAndroid) return true;
    final sl = GetIt.instance;
    try {
      if (sl.isRegistered<TorrentPrefs>() &&
          sl<TorrentPrefs>().usesTorrServer) {
        return true;
      }
      if (sl.isRegistered<DebridPrefs>() &&
          sl<DebridPrefs>().mode != DebridMode.off) {
        return true;
      }
    } catch (_) {
      // Prefs boxes not open yet: nothing is known to work.
    }
    return false;
  }

  static final Map<String, ({String title, int? year})> _titles = {};

  /// One row per torrent, best seeded first — the order [Knaben.filter] left.
  ///
  /// [post]/[get] are [Knaben]'s own HTTP seams, kept here so the mapping from
  /// a hit to a picker row is testable without a network.
  static Future<List<FoundStream>> scraper(
    FilmQuery q, {
    KnabenPost? post,
    KnabenGet? get,
  }) async {
    final meta = await titleLookup(q);
    if (meta == null) return const [];
    final hits = await Knaben.search(
      title: meta.title,
      series: q.isTv,
      year: meta.year,
      season: q.season,
      episode: q.episode,
      post: post,
      get: get,
    );
    return [for (final h in hits.take(maxRows)) _row(h)];
  }

  /// How [scraper] finds the title to search for. A seam for tests, which have
  /// no TMDB key to spend; production leaves it alone.
  @visibleForTesting
  static Future<({String title, int? year})?> Function(FilmQuery q)
  titleLookup = titleFor;

  /// The title (and year) a release name will carry, from TMDB.
  ///
  /// A show's first-air year is not always the season's, but release names for
  /// episodes are matched on title, season and episode — Knaben's filter skips
  /// the year for a series, so a stale year here costs nothing.
  static Future<({String title, int? year})?> titleFor(FilmQuery q) async {
    final key = '${q.isTv ? 'tv' : 'movie'}:${q.tmdbId}';
    final cached = _titles[key];
    if (cached != null) return cached;
    try {
      final json = await TmdbKey.getOrFallback(key);
      if (json is! Map) return null;
      final rawTitle = q.isTv
          ? json['name'] ?? json['original_name']
          : json['title'] ?? json['original_title'];
      final title = '${rawTitle ?? ''}'.trim();
      if (title.isEmpty) return null;
      final rawDate =
          '${(q.isTv ? json['first_air_date'] : json['release_date']) ?? ''}';
      final year = rawDate.length >= 4
          ? int.tryParse(rawDate.substring(0, 4))
          : null;
      final meta = (title: title, year: year);
      _titles[key] = meta;
      return meta;
    } catch (e) {
      debugPrint('[knaben] no TMDB title for ${q.tmdbId}: $e');
      return null;
    }
  }

  static FoundStream _row(KnabenHit hit) => FoundStream(
    url: hit.magnet(),
    server: 'Torrent',
    quality: qualityOf(hit.name),
    label: _label(hit),
    type: 'torrent',
  );

  static String _label(KnabenHit hit) => [
    hit.name,
    if (hit.seeders > 0) '${hit.seeders} seeds',
    if (hit.bytes != null) formatBytes(hit.bytes!),
  ].join(' · ');

  /// The size in the release name, the way the picker writes every other one.
  static String qualityOf(String name) {
    final m = RegExp(
      r'\b(2160p|4k|1080p|720p|576p|480p|360p)\b',
      caseSensitive: false,
    ).firstMatch(name);
    if (m == null) return 'Auto';
    final q = m.group(1)!.toLowerCase();
    return q == '2160p' || q == '4k' ? '4K' : q;
  }

  /// "1.4 GB" — the size a release name may not say but the API does.
  static String formatBytes(int bytes) {
    const units = ['B', 'KB', 'MB', 'GB', 'TB'];
    var value = bytes.toDouble();
    var unit = 0;
    while (value >= 1024 && unit < units.length - 1) {
      value /= 1024;
      unit++;
    }
    final digits = value >= 100 || unit == 0 ? 0 : 1;
    return '${value.toStringAsFixed(digits)} ${units[unit]}';
  }

  /// The entry the VyseTV sources screen lists, next to the scrapers.
  static final FilmSource entry = FilmSource(
    id: id,
    name: 'Torrents',
    note:
        'Knaben, a search over the public torrent sites — plays on the '
        'built-in engine or your debrid service',
    scraper: scraper,
    ready: () => ready,
  );
}
