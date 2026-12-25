import 'package:flutter/foundation.dart';
import 'package:hive/hive.dart';

import '../hive/safe_box.dart';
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

  bool _on = false;
  Set<String> _off = <String>{};
  bool _loaded = false;

  bool get isOn => _on;

  /// Ids to ask, in [portedFilmSources] order.
  List<String> get enabledIds => [
    for (final s in portedFilmSources)
      if (!_off.contains(s.id)) s.id,
  ];

  bool isEnabled(String id) => !_off.contains(id);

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

  /// Turns every ported source on or off at once, switching the whole set on
  /// when they are being enabled.
  Future<void> setAll(bool value) async {
    _off = value ? <String>{} : {for (final s in portedFilmSources) s.id};
    notifyListeners();
    await _saveOff();
    if (value && !_on) await setOn(true);
  }

  Future<void> _saveOff() async {
    if (Hive.isBoxOpen(boxName)) {
      await Hive.box(boxName).put(_keyOff, _off.toList()..sort());
    }
  }

  @visibleForTesting
  void debugReset({bool on = false, Set<String> off = const {}, bool loaded = true}) {
    _on = on;
    _off = {...off};
    _loaded = loaded;
  }
}
