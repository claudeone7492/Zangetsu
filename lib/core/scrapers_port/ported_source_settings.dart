import 'package:flutter/foundation.dart';
import 'package:hive/hive.dart';

import '../hive/safe_box.dart';
import 'anime/anime_registry.dart' show workingAnimeServers;
import 'port_film_source.dart';

/// Which vendored VyseTV sources are asked, and whether the whole set is on.
///
/// Off by default: asking 68 scrapers on every open is a lot of network for
/// someone who never asked for it. Box-guarded — no-ops when the box isn't
/// open, so a widget test can register the singleton without Hive.
class PortedSourceSettings extends ChangeNotifier {
  PortedSourceSettings._();

  static final PortedSourceSettings instance = PortedSourceSettings._();

  static const boxName = 'ported_source_prefs';
  static const _keyOn = 'on';
  static const _keyOff = 'off';
  static const _keyAnimeOff = 'animeOff';

  bool _on = false;
  Set<String> _off = <String>{};
  Set<String> _animeOff = <String>{};
  bool _loaded = false;

  bool get isOn => _on;

  /// Ids to ask, in [portedFilmSources] order.
  List<String> get enabledIds => [
    for (final s in portedFilmSources)
      if (!_off.contains(s.id)) s.id,
  ];

  bool isEnabled(String id) => !_off.contains(id);

  /// Anime servers to ask, in [animeServers] order (MegaPlay first).
  List<String> get animeEnabledIds => [
    for (final s in workingAnimeServers)
      if (!_animeOff.contains(s.name)) s.name,
  ];

  bool isAnimeEnabled(String name) => !_animeOff.contains(name);

  int get animeEnabledCount => animeEnabledIds.length;

  int get enabledCount => enabledIds.length;

  Future<void> load() async {
    if (_loaded) return;
    if (!Hive.isBoxOpen(boxName)) {
      try {
        await openBoxSafely(boxName);
      } catch (_) {
        _loaded = true;
        notifyListeners();
        return;
      }
    }
    final box = Hive.box(boxName);
    _on = box.get(_keyOn) == true;
    final raw = box.get(_keyOff);
    _off = raw is List ? {for (final e in raw) '$e'} : <String>{};
    final animeRaw = box.get(_keyAnimeOff);
    _animeOff = animeRaw is List
        ? {for (final e in animeRaw) '$e'}
        : <String>{};
    _loaded = true;
    notifyListeners();
  }

  Future<void> setOn(bool value) async {
    _on = value;
    _loaded = true;
    notifyListeners();
    if (Hive.isBoxOpen(boxName)) await Hive.box(boxName).put(_keyOn, value);
  }

  Future<void> setEnabled(String id, bool value) async {
    value ? _off.remove(id) : _off.add(id);
    _loaded = true;
    notifyListeners();
    await _saveOff();
  }

  Future<void> setAnimeEnabled(String name, bool value) async {
    value ? _animeOff.remove(name) : _animeOff.add(name);
    _loaded = true;
    notifyListeners();
    await _saveOff();
  }

  /// Turns every ported source on or off at once, switching the whole set on
  /// when they are being enabled.
  Future<void> setAll(bool value) async {
    _off = value ? <String>{} : {for (final s in portedFilmSources) s.id};
    _animeOff = value
        ? <String>{}
        : {for (final s in workingAnimeServers) s.name};
    notifyListeners();
    await _saveOff();
    if (value && !_on) await setOn(true);
  }

  Future<void> _saveOff() async {
    if (Hive.isBoxOpen(boxName)) {
      final box = Hive.box(boxName);
      await box.put(_keyOff, _off.toList()..sort());
      await box.put(_keyAnimeOff, _animeOff.toList()..sort());
    }
  }

  @visibleForTesting
  void debugReset({
    bool on = false,
    Set<String> off = const {},
    Set<String> animeOff = const {},
    bool loaded = true,
  }) {
    _on = on;
    _off = {...off};
    _animeOff = {...animeOff};
    _loaded = loaded;
  }
}
