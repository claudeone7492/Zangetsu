import 'package:flutter/foundation.dart' show debugPrint;

import '../models/video_source.dart';
import 'anime/anime_adapter.dart';
import 'anime/anime_meta.dart';
import 'common.dart';
import 'port_adapter.dart';
import 'ported_source_settings.dart';

/// Bridges the TMDB-keyed vendored sources into the app, which resolves by
/// episode URL instead. Everything here is additive: no own source is skipped,
/// and a port that finds nothing changes nothing.
class PortedSources {
  PortedSources._();

  /// The title/episode a ported lookup is for, or null when the app has no
  /// TMDB id for what is playing (the ports cannot be asked without one).
  static FilmQuery? queryFor({
    required int? tmdbId,
    required bool isTv,
    int? season,
    double? episodeNumber,
  }) {
    if (tmdbId == null || tmdbId <= 0) return null;
    if (!isTv) return FilmQuery(tmdbId: tmdbId, isTv: false);
    if (season == null || episodeNumber == null) {
      // A show without a known episode: ask for season 1 episode 1 is wrong,
      // so ask nothing.
      return null;
    }
    return FilmQuery(
      tmdbId: tmdbId,
      isTv: true,
      season: season,
      episode: episodeNumber.round(),
    );
  }

  /// Streams every enabled ported source has for [query]. Empty when the set is
  /// off, nothing is enabled, or every source failed.
  static Future<List<VideoSource>> resolve(
    FilmQuery query, {
    Duration timeout = const Duration(seconds: 25),
  }) async {
    final settings = PortedSourceSettings.instance;
    await settings.load();
    if (!settings.isOn) return const [];
    final ids = settings.enabledIds;
    if (ids.isEmpty) return const [];
    try {
      return await runPortedSources(query: query, only: ids, timeout: timeout);
    } catch (e) {
      debugPrint('[ported] resolve failed: $e');
      return const [];
    }
  }
}

/// Bridges VyseTV's anime servers into the app. They are keyed by AniList
/// identity rather than TMDB, so the MAL id the player already has is looked up
/// on AniList first (falling back to the title), and everything after that
/// behaves like a film source: parallel, timed out, additive.
class PortedAnime {
  PortedAnime._();

  /// Streams every enabled anime server has for [episode]. Empty when the set
  /// is off, nothing is enabled, or the title isn't on AniList.
  static Future<List<VideoSource>> resolve({
    int? malId,
    String? title,
    required int episode,
    Duration timeout = const Duration(seconds: 25),
  }) async {
    final settings = PortedSourceSettings.instance;
    await settings.load();
    if (!settings.isOn) return const [];
    final names = settings.animeEnabledIds;
    if (names.isEmpty) return const [];
    try {
      final anime =
          (malId != null && malId > 0 ? await AniList.byMalId(malId) : null) ??
          (title != null && title.trim().isNotEmpty
              ? await AniList.searchOne(title)
              : null);
      if (anime == null) return const [];
      return await runAnimeServers(
        anime: anime,
        episode: episode,
        only: names,
        timeout: timeout,
      );
    } catch (e) {
      debugPrint('[ported] anime resolve failed: $e');
      return const [];
    }
  }
}
