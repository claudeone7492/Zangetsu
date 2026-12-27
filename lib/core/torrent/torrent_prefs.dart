import 'package:hive/hive.dart';
import 'package:watch_app/core/hive/safe_box.dart';

/// Persists torrent behavior prefs. `allowMobileData` defaults to false =
/// torrents only run on Wi-Fi (protects mobile data).
class TorrentPrefs {
  static const String boxName = 'torrent_prefs';

  static Future<void> init() async {
    if (!Hive.isBoxOpen(boxName)) {
      await openBoxSafely(boxName);
    }
  }

  Box get _box => Hive.box(boxName);

  bool get allowMobileData =>
      _box.get('allowMobileData', defaultValue: false) as bool;

  Future<void> setAllowMobileData(bool value) =>
      _box.put('allowMobileData', value);

  // ── Engine tuning (ported from VyseTV's TorrServer settings) ──────────────

  /// Seed while the stream is open. Peers give more to those who give.
  bool get upload => _box.get('upload', defaultValue: true) as bool;
  Future<void> setUpload(bool value) => _box.put('upload', value);

  /// Peers one torrent may connect to. TorrServer runs 300 on desktop, 150 on
  /// phones; so does this.
  int get connections => (_box.get('connections', defaultValue: 150) as num).toInt();
  Future<void> setConnections(int value) => _box.put('connections', value);

  /// 0 = no limit. Both are KB/s, as the settings screen shows them.
  int get downloadLimitKb =>
      (_box.get('downloadLimitKb', defaultValue: 0) as num).toInt();
  Future<void> setDownloadLimitKb(int value) => _box.put('downloadLimitKb', value);

  int get uploadLimitKb =>
      (_box.get('uploadLimitKb', defaultValue: 0) as num).toInt();
  Future<void> setUploadLimitKb(int value) => _box.put('uploadLimitKb', value);
}
