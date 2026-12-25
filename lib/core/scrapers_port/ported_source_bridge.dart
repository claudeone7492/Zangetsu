import 'package:flutter/foundation.dart' show debugPrint;

import '../models/video_source.dart';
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
      return await runPortedSources(
        query: query,
        only: ids,
        timeout: timeout,
      );
    } catch (e) {
      debugPrint('[ported] resolve failed: $e');
      return const [];
    }
  }
}
