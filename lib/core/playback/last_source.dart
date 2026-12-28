import 'package:flutter/foundation.dart';
import 'package:hive/hive.dart';

import '../models/video_source.dart';

/// The stream each title was last played from, so picking it up again starts
/// on the server and quality the viewer chose instead of the highest one.
///
/// Ported from VyseTV 1.1.8 (`data/sources/last_source.dart`), rule for rule:
/// the same stream when it is still offered, else the same release
/// (`bingeGroup`), else the same label, else the same quality — and nothing
/// when the provider no longer lists any of those.
///
/// Kept on this device only: a stream URL can carry a debrid service's or a
/// provider's key, so it must never leave in a backup file.
class LastSourceEntry {
  const LastSourceEntry({
    required this.titleKey,
    required this.url,
    this.quality,
    this.label,
    this.audioLang,
    this.bingeGroup,
  });

  /// `'<sourceId>|<showId>'` — see [LastSource.key].
  final String titleKey;
  final String url;
  final String? quality;
  final String? label;
  final String? audioLang;
  final String? bingeGroup;

  /// Whether [s] is the very stream remembered.
  bool isExact(VideoSource s) => s.url == url;

  /// Whether [s] belongs to the same release (an addon that re-words its
  /// lines each time still names the same binge group).
  bool isSameRelease(VideoSource s) =>
      bingeGroup != null && s.bingeGroup == bingeGroup;

  Map<String, dynamic> toJson() => {
    'url': url,
    if (quality != null) 'quality': quality,
    if (label != null) 'label': label,
    if (audioLang != null) 'audioLang': audioLang,
    if (bingeGroup != null) 'bingeGroup': bingeGroup,
  };

  static LastSourceEntry? fromJson(String titleKey, Object? raw) {
    if (raw is! Map) return null;
    final url = raw['url'];
    if (url is! String || url.isEmpty) return null;
    return LastSourceEntry(
      titleKey: titleKey,
      url: url,
      quality: raw['quality'] as String?,
      label: raw['label'] as String?,
      audioLang: raw['audioLang'] as String?,
      bingeGroup: raw['bingeGroup'] as String?,
    );
  }
}

/// The last-played stream per title, kept in the `last_source` box.
abstract final class LastSource {
  static const String boxName = 'last_source';
  static const String _key = 'byTitle';

  /// Titles remembered; the oldest go first.
  static const int most = 300;

  /// The title's identity: its provider plus the id the history uses, so a
  /// title found on two providers keeps one memory each.
  static String key(String sourceId, String showId) => '$sourceId|$showId';

  static Map<String, dynamic> _all() {
    final raw = Hive.isBoxOpen(boxName) ? Hive.box(boxName).get(_key) : null;
    return raw is Map ? raw.cast<String, dynamic>() : {};
  }

  /// [source] just played [titleKey].
  static Future<void> remember({
    required String titleKey,
    required VideoSource source,
  }) async {
    final all = _all()..remove(titleKey);
    all[titleKey] = {
      'url': source.url,
      if (source.quality != null) 'quality': source.quality,
      if (source.label != null) 'label': source.label,
      if (source.audioLang != null) 'audioLang': source.audioLang,
      if (source.bingeGroup != null) 'bingeGroup': source.bingeGroup,
    };
    while (all.length > most) {
      all.remove(all.keys.first);
    }
    // The box is opened at boot (see injector); a caller that runs before
    // that — or in a test with no storage — just forgets this one write.
    if (!Hive.isBoxOpen(boxName)) return;
    try {
      await Hive.box(boxName).put(_key, all);
    } catch (e) {
      // A failed memory must never stop playback.
      debugPrint('[last_source] remember failed: $e');
    }
  }

  /// Where [titleKey] was last played from, if it was.
  static LastSourceEntry? of(String titleKey) =>
      LastSourceEntry.fromJson(titleKey, _all()[titleKey]);

  /// The remembered stream among [sources], or null when the provider no
  /// longer lists it — the caller then falls back to the default pick.
  static VideoSource? find(List<VideoSource> sources, {required String titleKey}) {
    final remembered = of(titleKey);
    if (remembered == null) return null;
    return match(sources, remembered);
  }

  /// The stream in [sources] that best answers [remembered].
  static VideoSource? match(
    List<VideoSource> sources,
    LastSourceEntry remembered,
  ) {
    if (sources.isEmpty) return null;
    for (final s in sources) {
      if (remembered.isExact(s)) return s;
    }
    for (final s in sources) {
      if (remembered.isSameRelease(s)) return s;
    }
    if (remembered.label != null) {
      for (final s in sources) {
        if (s.label == remembered.label && s.quality == remembered.quality) {
          return s;
        }
      }
    }
    if (remembered.quality != null) {
      for (final s in sources) {
        if (s.quality == remembered.quality) return s;
      }
    }
    return null;
  }
}
