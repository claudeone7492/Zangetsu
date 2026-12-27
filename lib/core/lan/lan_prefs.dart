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
    if (!Hive.isBoxOpen(boxName)) await openBoxSafely(boxName);
    if (!Hive.isBoxOpen(boxName)) return;
    await Hive.box(boxName).put(_enabledKey, value);
  }
}
