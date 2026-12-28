import 'package:hive/hive.dart';

import '../models/media_detail.dart';
import '../models/media_item.dart';
import '../stremio/stremio_ref.dart';

/// Where titles that are not out yet show (Settings > Appearance > Unreleased
/// titles, read from [UnreleasedPrefs]).
///
/// Ported from VyseTV 1.1.8 (`data/catalog/unreleased.dart`), rules intact.
enum UnreleasedMode {
  /// Kept off Home's hero and rows, Discover and catalog rows; Search still
  /// finds them.
  browse,

  /// Kept out of Search's results too.
  everywhere,

  /// Everything, as it comes.
  show,
}

/// Titles that are not out yet: a TMDB film or show dated after today.
///
/// A title from an addon with no date is taken as out (those lists often give
/// none), so only a date to come keeps it back — the same rule as upstream.
abstract final class Unreleased {
  static UnreleasedMode get mode => UnreleasedPrefs.mode;

  /// Whether [m] is not out yet on [now] (today when null).
  static bool notOut(MediaItem m, {DateTime? now}) {
    final t = now ?? DateTime.now();
    final year = m.year;
    if (year == null) return false;
    return year > t.year;
  }

  /// Whether [d] is not out yet — a start date after [now] (today when null).
  static bool notOutDetail(MediaDetail d, {DateTime? now}) {
    final start = d.startDate;
    if (start == null) return false;
    return start.isAfter(now ?? DateTime.now());
  }

  /// [l] as browsing shows it: Home, Discover and catalog rows.
  static List<MediaItem> browsing(
    List<MediaItem> l, {
    UnreleasedMode? mode,
    DateTime? now,
  }) => (mode ?? Unreleased.mode) == UnreleasedMode.show
      ? l
      : [
          for (final m in l)
            if (!notOut(m, now: now)) m,
        ];

  /// [l] as Search shows it.
  static List<MediaItem> searching(
    List<MediaItem> l, {
    UnreleasedMode? mode,
    DateTime? now,
  }) => (mode ?? Unreleased.mode) == UnreleasedMode.everywhere
      ? [
          for (final m in l)
            if (!notOut(m, now: now)) m,
        ]
      : l;

  /// Whether [m] comes from an addon, whose lists carry no usable date.
  static bool fromAddon(MediaItem m) =>
      m.sourceId == stremioSourceId || m.sourceId.startsWith('addon:');
}

/// The chosen [UnreleasedMode], kept in the shared `app_prefs` box.
abstract final class UnreleasedPrefs {
  static const String boxName = 'app_prefs';
  static const String key = 'unreleasedMode';

  static UnreleasedMode get mode {
    final raw = Hive.isBoxOpen(boxName) ? Hive.box<dynamic>(boxName).get(key) : null;
    return UnreleasedMode.values.firstWhere(
      (m) => m.name == raw,
      orElse: () => UnreleasedMode.browse,
    );
  }

  static Future<void> setMode(UnreleasedMode mode) async {
    if (!Hive.isBoxOpen(boxName)) return;
    await Hive.box<dynamic>(boxName).put(key, mode.name);
  }
}
