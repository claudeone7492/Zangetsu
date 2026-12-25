import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:hive/hive.dart';

import '../hive/safe_box.dart';
import 'radio_station.dart';

/// Favourites, recently played and user-added streams.
///
/// VyseTV keeps these in SharedPreferences; this app standardised on Hive, so
/// the same three lists live in one box. Box-guarded: a widget test can touch
/// this without opening Hive.
class RadioLibrary {
  RadioLibrary._();

  static const boxName = 'radio_prefs';
  static const _favsKey = 'favorites';
  static const _recentsKey = 'recents';
  static const _customKey = 'custom';

  static final favorites = ValueNotifier<List<RadioStation>>(const []);
  static final recents = ValueNotifier<List<RadioStation>>(const []);
  static final custom = ValueNotifier<List<RadioStation>>(const []);

  static bool _loaded = false;

  static Future<void> reload() async {
    try {
      if (!Hive.isBoxOpen(boxName)) await openBoxSafely(boxName);
      final box = Hive.box(boxName);
      favorites.value = _decodeList(box.get(_favsKey));
      recents.value = _decodeList(box.get(_recentsKey));
      custom.value = _decodeList(box.get(_customKey));
    } catch (_) {
      // An unreadable box leaves the lists empty; nothing here is essential.
    }
    _loaded = true;
  }

  static Future<void> _ensureLoaded() async {
    if (!_loaded) await reload();
  }

  static bool isFavorite(String id) => favorites.value.any((s) => s.id == id);

  static Future<void> setFavorite(RadioStation station, bool fav) async {
    await _ensureLoaded();
    final next = [...favorites.value]..removeWhere((s) => s.id == station.id);
    if (fav) next.insert(0, station);
    favorites.value = next;
    await _save(_favsKey, next);
  }

  static Future<void> toggleFavorite(RadioStation station) =>
      setFavorite(station, !isFavorite(station.id));

  static Future<void> recordRecent(RadioStation station) async {
    await _ensureLoaded();
    final next = [
      station,
      ...recents.value.where((s) => s.id != station.id),
    ].take(30).toList();
    recents.value = next;
    await _save(_recentsKey, next);
  }

  static Future<void> clearRecents() async {
    await _ensureLoaded();
    recents.value = const [];
    if (Hive.isBoxOpen(boxName)) await Hive.box(boxName).delete(_recentsKey);
  }

  static Future<void> addCustom(RadioStation station) async {
    await _ensureLoaded();
    final next = [station, ...custom.value.where((s) => s.id != station.id)];
    custom.value = next;
    await _save(_customKey, next);
  }

  static Future<void> removeCustom(String id) async {
    await _ensureLoaded();
    final next = [
      for (final s in custom.value)
        if (s.id != id) s,
    ];
    custom.value = next;
    await _save(_customKey, next);
    if (isFavorite(id)) {
      await setFavorite(stationById(id) ?? customStation(id), false);
    }
  }

  /// Only used to clear a favourite whose station was just removed.
  static RadioStation? stationById(String id) {
    for (final s in [...favorites.value, ...recents.value, ...custom.value]) {
      if (s.id == id) return s;
    }
    return null;
  }

  static RadioStation customStation(String id) =>
      RadioStation(id: id, name: '', streamUrl: '', source: 'custom');

  static Future<void> _save(String key, List<RadioStation> items) async {
    if (!Hive.isBoxOpen(boxName)) return;
    await Hive.box(
      boxName,
    ).put(key, json.encode([for (final s in items) s.toJson()]));
  }

  static List<RadioStation> _decodeList(Object? raw) {
    if (raw is! String || raw.isEmpty) return const [];
    try {
      final decoded = json.decode(raw);
      if (decoded is! List) return const [];
      return [
        for (final e in decoded)
          if (e is Map) RadioStation.fromJson(Map<String, dynamic>.from(e)),
      ];
    } catch (_) {
      return const [];
    }
  }

  @visibleForTesting
  static void debugReset() {
    favorites.value = const [];
    recents.value = const [];
    custom.value = const [];
    _loaded = true;
  }
}
