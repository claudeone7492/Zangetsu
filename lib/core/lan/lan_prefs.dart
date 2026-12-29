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

  // ── Devices that were added by hand ──────────────────────────────────────

  static const _manualPeersKey = 'manualPeers';

  /// Devices added by `host:port` instead of being heard on the beacon — a
  /// network that drops broadcast (guest Wi-Fi, most mesh setups), or a peer on
  /// another subnet. Kept so the pair survives a restart, like VyseTV's
  /// `manualPeers`.
  static List<String> get manualPeers {
    final saved = _box?.get(_manualPeersKey);
    if (saved is! List) return const [];
    return [
      for (final p in saved)
        if ('$p'.trim().isNotEmpty) '$p'.trim(),
    ];
  }

  static Future<void> setManualPeers(List<String> peers) async {
    if (_box == null) await openBoxSafely(boxName);
    await _box?.put(_manualPeersKey, peers);
  }

  /// Adds [endpoint] (`host:port`) to the saved list, ignoring duplicates.
  static Future<void> addManualPeer(String endpoint) async {
    final e = endpoint.trim();
    if (e.isEmpty) return;
    final peers = manualPeers;
    if (peers.contains(e)) return;
    await setManualPeers([...peers, e]);
  }

  static Future<void> removeManualPeer(String endpoint) async {
    final peers = manualPeers.where((p) => p != endpoint.trim()).toList();
    await setManualPeers(peers);
  }
}
