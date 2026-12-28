// Finds another site's copy of a manga, so a chapter missing on one site can
// be read on another without searching by hand.
//
// Ported from VyseTV 1.1.8 (`MergedMangaLinks.searchCandidates`): the title is
// searched across a handful of reading sources at once, each answer is cut to
// its first few hits, failures are dropped rather than thrown, and the exact
// title comes first. What is left here is the fan-out — which sources to ask
// and how long to wait — with the searching injected, so it can be tested
// without a source.

import 'dart:async';

import '../models/episode.dart';
import '../models/media_item.dart';
import '../models/provider_info.dart';
import 'cross_source_merge.dart';

/// Searches one source for [query]; answers its first page.
typedef MirrorSearch = Future<List<MediaItem>> Function(
  String sourceId,
  String query,
);

/// Reads one title's chapter list from its own source.
typedef MirrorChapters = Future<List<Episode>> Function(MangaMirror mirror);

abstract final class MangaMirrors {
  /// How many sources are asked at once. A title rarely runs on more than a
  /// handful of the sites installed, and every source asked is a request.
  static const int sourceLimit = 8;

  /// How many hits one source contributes.
  static const int perSource = 4;

  static const Duration perSourceTimeout = Duration(seconds: 6);

  /// Other sites that have [title], the exact title first, at most one per
  /// source. Never throws: a source that fails or times out is dropped.
  ///
  /// [sourceIds] are the sources to ask (from
  /// `SourceRepository.mangaReadableSources`); [ownSourceId] is left out.
  static Future<List<MangaMirror>> find(
    String title, {
    required Iterable<String> sourceIds,
    required MirrorSearch search,
    String? ownSourceId,
    int limit = sourceLimit,
    Duration timeout = perSourceTimeout,
  }) async {
    final query = title.trim();
    if (query.isEmpty) return const [];

    final picked = <String>[];
    for (final id in sourceIds) {
      if (id == ownSourceId || picked.contains(id)) continue;
      picked.add(id);
      if (picked.length >= limit) break;
    }
    if (picked.isEmpty) return const [];

    final found = <MediaItem>[];
    Future<void> ask(String id) => search(id, query)
        .timeout(timeout)
        .then((items) => found.addAll(items.take(perSource)))
        .catchError((Object _) {});

    await Future.wait([for (final id in picked) ask(id)]);

    final want = normalizeTitleKey(query);
    found.sort((a, b) {
      final am = normalizeTitleKey(a.title) == want ? 0 : 1;
      final bm = normalizeTitleKey(b.title) == want ? 0 : 1;
      return am.compareTo(bm);
    });

    final out = <MangaMirror>[];
    final seen = <String>{};
    for (final m in found) {
      if (m.type != ProviderType.manga) continue;
      if (ownSourceId != null && m.sourceId == ownSourceId && m.title == title) {
        continue;
      }
      if (!titlesMatch(title, m.title)) continue;
      if (!seen.add('${m.sourceId}\u0000${m.id}')) continue;
      out.add(MangaMirror.of(m));
    }
    return out;
  }

  /// [mirror]'s chapters, oldest first, or an empty list when it can't be read.
  static Future<List<Episode>> chaptersOf(
    MangaMirror mirror, {
    required MirrorChapters chapters,
  }) async {
    try {
      final list = await chapters(mirror);
      return [...list]..sort(_byNumber);
    } catch (_) {
      return const [];
    }
  }

  static int _byNumber(Episode a, Episode b) {
    final an = a.number;
    final bn = b.number;
    if (an != null && bn != null) return an.compareTo(bn);
    if (an != null) return -1;
    if (bn != null) return 1;
    return a.title.compareTo(b.title);
  }

  /// The index in [chapters] of the chapter the reader was on, given the
  /// chapter they were reading at [mirror]-less [current]. See
  /// [bestMatchingChapterIndex].
  static int indexFor(
    List<Episode> chapters, {
    required Episode? current,
    int fallback = 0,
  }) => bestMatchingChapterIndex(
    chapters,
    previousNumber: current?.number,
    previousLabel: current?.title,
    fallbackIndex: fallback,
  );
}
