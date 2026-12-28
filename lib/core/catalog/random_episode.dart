import 'dart:math' as math;

import '../models/episode.dart';

/// A random episode that is out, for a show's "Random episode": every one out
/// has the same chance, whichever season it is in. Specials are the caller's
/// to leave out.
///
/// Ported from VyseTV 1.1.8 (`data/catalog/random_episode.dart`). Upstream
/// weighs seasons by their episode count and re-draws when the pick has not
/// aired, which lands on the same distribution — uniform over the aired
/// episodes — so this draws straight from the aired ones.
///
/// [aired] decides whether one has aired; the default reads the episode's
/// own `date` (`yyyy-MM-dd` or `yyyy-MM-dd HH:mm`) and treats one with no
/// date as aired, which is what a source that lists an episode means. Null
/// when none has aired.
(Episode, int)? randomEpisode(
  List<Episode> episodes, {
  bool Function(Episode episode)? aired,
  DateTime? now,
  math.Random? random,
}) {
  final out = aired ?? (e) => isAired(e, now: now);
  final pool = <(Episode, int)>[
    for (final e in episodes)
      if (out(e)) (e, episodeSeasonNumber(e)),
  ];
  if (pool.isEmpty) return null;
  return pool[(random ?? math.Random()).nextInt(pool.length)];
}

/// Whether [e] has aired by [now] (today when null).
///
/// An episode flagged as unavailable never has. One with a date has aired
/// once that day is today or past; one with no date is taken as aired.
bool isAired(Episode e, {DateTime? now}) {
  if (e.unavailable != null) return false;
  final raw = e.date?.trim() ?? '';
  if (raw.isEmpty) return true;
  final t = now ?? DateTime.now();
  final today = '${t.year.toString().padLeft(4, '0')}-'
      '${t.month.toString().padLeft(2, '0')}-'
      '${t.day.toString().padLeft(2, '0')}';
  if (raw.length < 10) {
    final year = int.tryParse(raw.length >= 4 ? raw.substring(0, 4) : raw);
    return year == null || year <= t.year;
  }
  return raw.substring(0, 10).compareTo(today) <= 0;
}
