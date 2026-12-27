import 'dart:convert';

import '../backup/library_backup.dart';
import '../backup/settings_backup.dart';
import '../playback/resume_store.dart';
import '../sync/cross_device_sync.dart';
import 'lan_prefs.dart';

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

  static const version = 2;

  /// Everything this device is willing to send, ready to hand over.
  ///
  /// Each bundle is gated by its own switch in Settings › LAN sync, so a viewer
  /// can share positions without their library. A switch turned off means the
  /// bundle is neither sent nor taken, and both sides leave each other alone —
  /// an empty bundle would otherwise read as "this device has nothing" and be
  /// merged as such.
  Map<String, dynamic> snapshot() => {
    'version': version,
    'bundles': {
      if (LanPrefs.positions)
        'resume': {
          'entries': {for (final e in _positions().entries) e.key: e.value},
          // Deletions travel with the positions they cancel, which is what
          // stops the other device handing a removed mark back.
          'deleted': resume.deletedSnapshot(),
        },
      if (LanPrefs.settings) 'settings': {'entries': _settings.flatten()},
      if (LanPrefs.library)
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
    if (LanPrefs.positions) await _mergePositions(bundles['resume']);
    if (LanPrefs.settings) await _fillSettings(bundles['settings']);
    if (LanPrefs.library) await _mergeLibrary(bundles['library']);
    return snapshot();
  }

  Future<void> _mergePositions(Object? bundle) async {
    // Deletions first: a mark the other device removed must not be merged back
    // in, whatever else this exchange carries.
    await _applyDeletions(_deleted(bundle));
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

  Future<void> _applyDeletions(Map<String, int> deleted) async {
    if (deleted.isEmpty) return;
    try {
      await resume.applyDeleted(deleted);
    } catch (_) {
      // The positions that remain are still worth merging.
    }
  }

  /// The `deleted` map of a resume bundle: key → ms since epoch. Any other
  /// shape is read as "no deletions", which is what an older device sends.
  static Map<String, int> _deleted(Object? bundle) {
    if (bundle is! Map) return const {};
    final raw = bundle['deleted'];
    if (raw is! Map) return const {};
    return {
      for (final e in raw.entries)
        if (e.value is num) '${e.key}': (e.value as num).toInt(),
    };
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
