import 'dart:convert';

import 'package:hive/hive.dart';

/// One category of state the account keeps in step across devices.
///
/// [snapshot] is everything of the kind on this device, by key. [apply] puts
/// one key back (null removes it). [resolve] decides what the device ends up
/// with when this device and the account have both moved since the last sync;
/// the default is a per-key three-way merge.
class SyncKind {
  const SyncKind({
    required this.id,
    required this.snapshot,
    required this.apply,
    this.resolve,
  });

  /// The bundle name in the cloud payload: "settings", "library", …
  final String id;

  final Future<Map<String, Object?>> Function() snapshot;

  final Future<void> Function(String key, Object? value) apply;

  /// Replaces the default three-way merge. Runs before [apply]; whatever it
  /// returns is both applied and written back to the account.
  final Future<Map<String, Object?>> Function(
    Map<String, Object?> base,
    Map<String, Object?> local,
    Map<String, Object?> remote,
  )?
  resolve;
}

/// What a three-way merge did, so a screen can say more than "synced".
class MergeOutcome {
  const MergeOutcome(
    this.values, {
    this.pulled = 0,
    this.pushed = 0,
    this.merged = 0,
    this.conflicts = 0,
  });

  final Map<String, Object?> values;
  final int pulled;
  final int pushed;
  final int merged;
  final int conflicts;

  int get touched => pulled + pushed + merged;
}

/// The rule for one key: the side that changed beats the side that did not, and
/// when both changed the device in hand keeps its value.
///
/// [base] is what the two devices agreed on last time. A key missing from a map
/// means "not on that side", which is how a reset or a removal travels: if the
/// other side still holds the old value and this side dropped it, the drop is
/// the change and it wins.
MergeOutcome threeWayMerge(
  Map<String, Object?> base,
  Map<String, Object?> local,
  Map<String, Object?> remote,
) {
  final out = <String, Object?>{...local};
  var pulled = 0, pushed = 0, merged = 0, conflicts = 0;
  final keys = <String>{...base.keys, ...local.keys, ...remote.keys};
  for (final key in keys) {
    final inBase = base.containsKey(key);
    final inLocal = local.containsKey(key);
    final inRemote = remote.containsKey(key);
    final was = base[key];
    final mine = local[key];
    final theirs = remote[key];

    final localChanged = inLocal != inBase || (inLocal && !_same(mine, was));
    final remoteChanged =
        inRemote != inBase || (inRemote && !_same(theirs, was));

    if (!localChanged && !remoteChanged) continue;
    if (remoteChanged && !localChanged) {
      if (inRemote) {
        out[key] = theirs;
      } else {
        out.remove(key);
      }
      pulled++;
      continue;
    }
    if (localChanged && !remoteChanged) {
      pushed++;
      continue;
    }
    // Both sides moved.
    if (_same(mine, theirs)) continue; // same edit twice
    conflicts++;
    merged++;
  }
  return MergeOutcome(
    out,
    pulled: pulled,
    pushed: pushed,
    merged: merged,
    conflicts: conflicts,
  );
}

/// Value equality for payload data: maps and lists compare by content, because
/// the same setting comes back from JSON as a fresh object every time.
abstract final class SyncValues {
  static bool same(Object? a, Object? b) => _same(a, b);
}

bool _same(Object? a, Object? b) {
  if (a is Map && b is Map) {
    if (a.length != b.length) return false;
    for (final k in a.keys) {
      if (!b.containsKey(k) || !_same(a[k], b[k])) return false;
    }
    return true;
  }
  if (a is List && b is List) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (!_same(a[i], b[i])) return false;
    }
    return true;
  }
  return a == b;
}

/// The last state each kind was synced to, per kind, kept on the device.
///
/// It cannot live in the account: three-way merge needs to know what *this*
/// device saw last, which differs between a new phone and an old one.
class SyncBaseStore {
  static const boxName = 'sync_base';

  Future<Map<String, Object?>> read(String kind) async {
    if (!Hive.isBoxOpen(boxName)) return const {};
    final raw = Hive.box<String>(boxName).get(kind);
    if (raw == null) return const {};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return const {};
      return Map<String, Object?>.from(decoded);
    } catch (_) {
      return const {};
    }
  }

  Future<void> write(String kind, Map<String, Object?> values) async {
    if (!Hive.isBoxOpen(boxName)) return;
    await Hive.box<String>(boxName).put(kind, jsonEncode(values));
  }
}
