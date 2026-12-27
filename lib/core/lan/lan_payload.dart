import 'dart:convert';

import '../backup/library_backup.dart';
import '../backup/settings_backup.dart';
import '../playback/resume_store.dart';
import '../sync/cross_device_sync.dart';

/// What two devices on the same Wi-Fi exchange, and how it lands.
///
/// The same three things the account carries — positions, preferences, the
/// library — in the same bundle shape, so a phone that has just synced over
/// Wi-Fi and one that has just synced through the account agree about what a
/// bundle is.
///
/// The rules differ on purpose. Positions and the library merge (a further-along
/// mark wins, lists unite). Preferences only fill gaps: on a LAN there is no
/// baseline and no shared clock, so a key both sides hold keeps the value of the
/// device in hand rather than one of two guesses. Both sides converge for
/// positions and lists; a preference edited on both at once settles at the next
/// account sync, which does have the baseline.
class LanPayload {
  LanPayload({
    required this.resume,
    SettingsBackup? settings,
    LibraryBackup? library,
  }) : _settings = settings ?? SettingsBackup(),
       _library = library ?? LibraryBackup();

  final ResumeStore resume;
  final SettingsBackup _settings;
  final LibraryBackup _library;

  static const version = 1;

  /// Everything this device holds, ready to send.
  Map<String, dynamic> snapshot() => {
    'version': version,
    'bundles': {
      'resume': {
        'entries': {for (final e in _positions().entries) e.key: e.value},
      },
      'settings': {'entries': _settings.flatten()},
      'library': {
        'entries': {'all': _library.build()},
      },
    },
    'updatedAt': DateTime.now().toUtc().toIso8601String(),
  };

  Map<String, Map<String, Object?>> _positions() {
    try {
      return {
        for (final e in resume.snapshot().entries) e.key: {...e.value},
      };
    } catch (_) {
      return const {};
    }
  }

  /// Takes the other device's payload in and answers with what this device
  /// holds afterwards, so the caller can send the union straight back.
  Future<Map<String, dynamic>> apply(Map<String, dynamic> remote) async {
    final bundles = _bundles(remote);
    await _mergePositions(bundles['resume']);
    await _fillSettings(bundles['settings']);
    await _mergeLibrary(bundles['library']);
    return snapshot();
  }

  Future<void> _mergePositions(Object? bundle) async {
    final entries = {
      for (final e in _entries(bundle).entries)
        if (e.value is Map) e.key: Map<String, Object?>.from(e.value as Map),
    };
    if (entries.isEmpty) return;
    final mine = _positions();
    final merged = CrossDeviceSync.merge(mine, entries);
    final changed = <String, Map<String, Object?>>{
      for (final e in merged.entries)
        if (!CrossDeviceSync.sameEntry(mine[e.key], e.value)) e.key: e.value,
    };
    if (changed.isEmpty) return;
    try {
      await resume.applySnapshot(changed);
    } catch (_) {
      // A device that refuses half a merge keeps what it had; the next round
      // offers it again.
    }
  }

  /// A preference this device has never set is taken; one it has is kept.
  Future<void> _fillSettings(Object? bundle) async {
    final entries = _entries(bundle);
    if (entries.isEmpty) return;
    final mine = _settings.flatten();
    for (final e in entries.entries) {
      if (mine.containsKey(e.key)) continue;
      await _settings.putFlat(e.key, e.value);
    }
  }

  Future<void> _mergeLibrary(Object? bundle) async {
    final all = _entries(bundle)['all'];
    if (all is! Map || all.isEmpty) return;
    try {
      await _library.merge(plainMap(all));
    } catch (_) {
      // A malformed library from a device on the Wi-Fi is not worth failing
      // the whole exchange for.
    }
  }

  static Map<String, dynamic> _bundles(Map<String, dynamic> payload) {
    final bundles = payload['bundles'];
    if (bundles is! Map) return const {};
    return {
      for (final e in bundles.entries)
        if (e.value is Map)
          '${e.key}': Map<String, dynamic>.from(e.value as Map),
    };
  }

  /// Bundle entries as they travel: positions and library items are maps,
  /// preferences are the flat values themselves.
  static Map<String, Object?> _entries(Object? bundle) {
    if (bundle is! Map) return const {};
    final entries = bundle['entries'];
    if (entries is! Map) return const {};
    return {for (final e in entries.entries) '${e.key}': e.value};
  }
}

/// A payload that has been through JSON has plain types Hive accepts; one built
/// in memory may not (an unmodifiable map, a typed list). JSON is the cheapest
/// way to be sure, and these payloads are small.
Map<String, dynamic> plainMap(Object raw) =>
    Map<String, dynamic>.from(jsonDecode(jsonEncode(raw)) as Map);
