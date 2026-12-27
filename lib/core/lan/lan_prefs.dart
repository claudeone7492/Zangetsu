import 'package:hive/hive.dart';
import 'package:watch_app/core/hive/safe_box.dart';

/// Whether this device talks to the account's other devices on the Wi-Fi.
///
/// On by default: the exchange never leaves the local network, is signed with a
/// key derived from the account, and is the difference between "the TV knows
/// where I stopped" and "it does not". A viewer who does not want it can say so
/// in Settings; the choice survives restarts.
class LanPrefs {
  const LanPrefs._();

  static const boxName = 'lan_prefs';
  static const _enabledKey = 'enabled';

  static Future<void> init() async {
    if (!Hive.isBoxOpen(boxName)) await openBoxSafely(boxName);
  }

  static bool get enabled {
    final box = Hive.isBoxOpen(boxName) ? Hive.box(boxName) : null;
    final saved = box?.get(_enabledKey);
    return saved is bool ? saved : true;
  }

  static Future<void> setEnabled(bool value) async {
    if (_box == null) await openBoxSafely(boxName);
    await _box?.put(_enabledKey, value);
  }

  // ── What travels ─────────────────────────────────────────────────────────
  //
  // Three separate switches, because the three things are not equally
  // sensitive: a viewer may want the TV to know where they stopped without
  // that TV also collecting their library. All default on, which is the
  // behaviour before the switches existed.

  static Box? get _box => Hive.isBoxOpen(boxName) ? Hive.box(boxName) : null;

  static bool _flag(String key) {
    final saved = _box?.get(key);
    return saved is bool ? saved : true;
  }

  static Future<void> _setFlag(String key, bool value) async {
    if (_box == null) await openBoxSafely(boxName);
    await _box?.put(key, value);
  }

  /// Where each title was left off.
  static bool get positions => _flag('positions');
  static Future<void> setPositions(bool v) => _setFlag('positions', v);

  /// Preferences (theme, player options…) — filled, never overwritten.
  static bool get settings => _flag('settings');
  static Future<void> setSettings(bool v) => _setFlag('settings', v);

  /// My List and the rest of the library.
  static bool get library => _flag('library');
  static Future<void> setLibrary(bool v) => _setFlag('library', v);
}
