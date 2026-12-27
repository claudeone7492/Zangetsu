import 'package:flutter/foundation.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../hive/safe_box.dart';
import '../models/media_item.dart';

/// One title in a search, and every source that carries it.
///
/// A novel is routinely on four sites at once under the same name. Merged, that
/// is one card that says so and opens the first source that has it; unmerged it
/// is four cards, which is the default because a site's own edition, translation
/// and chapter count are the reason to pick it.
class NovelHit {
  const NovelHit({required this.item, required this.sources});

  final MediaItem item;

  /// The source ids that answered with this title, strongest first.
  final List<String> sources;

  bool get several => sources.length > 1;
}

/// Folds a title to what makes two listings the same book: case, punctuation
/// and spacing are noise, and a leading article is too.
@visibleForTesting
String novelKey(String title) {
  final folded = title
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z0-9]+'), ' ')
      .trim();
  return folded.startsWith('the ') ? folded.substring(4) : folded;
}

/// [items] as one entry per title, in the order they were first seen.
///
/// A title with no letters at all is never merged: an empty key would fold an
/// entire library into one card.
List<NovelHit> mergeNovelHits(Iterable<MediaItem> items) {
  final byKey = <String, NovelHit>{};
  final out = <NovelHit>[];
  for (final item in items) {
    final key = novelKey(item.title);
    if (key.isEmpty) {
      out.add(NovelHit(item: item, sources: [item.sourceId]));
      continue;
    }
    final found = byKey[key];
    if (found == null) {
      final hit = NovelHit(item: item, sources: [item.sourceId]);
      byKey[key] = hit;
      out.add(hit);
      continue;
    }
    if (!found.sources.contains(item.sourceId)) {
      final sources = [...found.sources, item.sourceId];
      // The first listing keeps the card, unless it is the one without a
      // cover and this one has a picture to show.
      final better =
          (found.item.cover ?? '').isEmpty && (item.cover ?? '').isNotEmpty;
      final merged = NovelHit(
        item: better ? item : found.item,
        sources: sources,
      );
      byKey[key] = merged;
      out[out.indexOf(found)] = merged;
    }
  }
  return out;
}

/// Which sources a novel search asks, and whether its answers are merged.
///
/// Kept in `ui_prefs` beside the other look choices: it is how the tab reads,
/// not a property of the source library, so it is not part of a settings backup
/// and a fresh install asks every source and merges nothing.
class NovelSearchPrefs {
  const NovelSearchPrefs._();

  static const String boxName = 'ui_prefs';
  static const String _hiddenKey = 'novelHiddenSources';
  static const String _mergeKey = 'novelMerge';

  /// Bumped on change so an open Novels tab re-reads its choice.
  static final ValueNotifier<int> revision = ValueNotifier<int>(0);

  static Set<String> _hidden = {};
  static bool _merge = false;

  /// Source ids the user turned off. Every source not here is asked.
  static Set<String> get hidden => _hidden;

  static bool get merge => _merge;

  static bool asks(String sourceId) => !_hidden.contains(sourceId);

  static Future<void> load() async {
    if (!Hive.isBoxOpen(boxName)) await openBoxSafely<dynamic>(boxName);
    if (!Hive.isBoxOpen(boxName)) return;
    final box = Hive.box<dynamic>(boxName);
    final raw = box.get(_hiddenKey);
    _hidden = raw is List ? {for (final id in raw) '$id'} : {};
    _merge = box.get(_mergeKey) == true;
  }

  static Future<void> setAsks(String sourceId, bool asks) async {
    final next = {..._hidden};
    if (asks) {
      next.remove(sourceId);
    } else {
      next.add(sourceId);
    }
    _hidden = next;
    revision.value++;
    final box = await _box();
    await box?.put(_hiddenKey, next.toList());
  }

  static Future<void> setMerge(bool merge) async {
    _merge = merge;
    revision.value++;
    final box = await _box();
    await box?.put(_mergeKey, merge);
  }

  static Future<Box<dynamic>?> _box() async {
    if (!Hive.isBoxOpen(boxName)) await openBoxSafely<dynamic>(boxName);
    return Hive.isBoxOpen(boxName) ? Hive.box<dynamic>(boxName) : null;
  }
}
