import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:get_it/get_it.dart';

import '../models/media_item.dart';
import 'tmdb.dart';

/// What the app asks TMDB about a title once, when it opens: its ratings
/// (with the content descriptors ratings boards publish, for the content
/// warning), its IMDb id and its own language (for the sources' country tags
/// and for finding servers in your language). One request per title, kept
/// while the app runs.
///
/// Ported from VyseTV 1.1.8 (`data/catalog/title_facts.dart`).
abstract final class TitleFacts {
  static final _cache = <String, Future<Map<String, dynamic>>>{};

  static String _key(int tmdbId, bool tv) => '${tv ? 'tv' : 'movie'}/$tmdbId';

  /// TMDB's details of [tmdbId] with its ratings and external ids appended.
  /// A failure isn't kept, so the next ask tries again; it answers with an
  /// empty map rather than throwing, like the content warning expects.
  static Future<Map<String, dynamic>> of(int tmdbId, {required bool tv}) {
    final key = _key(tmdbId, tv);
    return _cache.putIfAbsent(key, () async {
      try {
        final r = await GetIt.instance<Dio>().get<dynamic>(
          '${Tmdb.base}/$key',
          queryParameters: {
            'append_to_response': tv
                ? 'content_ratings,external_ids'
                : 'release_dates,external_ids',
          },
        );
        final data = r.data;
        return data is Map ? Map<String, dynamic>.from(data) : const {};
      } catch (_) {
        _cache.remove(key);
        return const {};
      }
    });
  }

  /// [item]'s own language, as TMDB writes it ('en', 'ko', 'hi'); null when
  /// it isn't a TMDB title or nothing is known.
  static Future<String?> languageOfItem(MediaItem item) {
    final id = item.tmdbId;
    if (id == null || id <= 0) return Future.value();
    return language(id, isTv: item.tmdbIsTv);
  }

  /// [tmdbId]'s original language; null when it isn't known.
  static Future<String?> language(int tmdbId, {required bool isTv}) async {
    final l = (await of(tmdbId, tv: isTv))['original_language'];
    return l is String && l.isNotEmpty ? l : null;
  }

  /// [tmdbId]'s IMDb id ('tt…'), a film's at the top and a show's in
  /// external_ids; null when it has none or nothing is known.
  static Future<String?> imdbId(int tmdbId, {required bool isTv}) async {
    final j = await of(tmdbId, tv: isTv);
    final id = j['imdb_id'] ?? (j['external_ids'] as Map?)?['imdb_id'];
    return id is String && id.startsWith('tt') ? id : null;
  }

  /// TMDB's average vote, and how many people gave one; null when unknown.
  static Future<(double, int)?> rating(int tmdbId, {required bool isTv}) async {
    final j = await of(tmdbId, tv: isTv);
    final avg = j['vote_average'];
    final count = j['vote_count'];
    if (avg is! num) return null;
    return (avg.toDouble(), count is num ? count.toInt() : 0);
  }

  @visibleForTesting
  static void reset() => _cache.clear();
}
