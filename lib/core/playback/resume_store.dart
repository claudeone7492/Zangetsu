import 'package:flutter/foundation.dart';
import 'package:hive/hive.dart';
import 'package:watch_app/core/hive/safe_box.dart';
import 'package:watch_app/core/hive/hive_key.dart';

import '../privacy/incognito_mode.dart';
import '../profiles/profile_scope.dart';

/// A saved playback position for one episode.
class ResumeMark {
  ResumeMark({
    required this.position,
    required this.duration,
    this.markedWatched = false,
  });
  final Duration position;
  final Duration duration;

  /// Set by hand from the episode list rather than inferred from playback.
  /// Stored separately instead of faking a position: a made-up duration would
  /// report a bogus progress fraction, and there'd be no way to tell a manual
  /// mark from a genuinely finished episode when unmarking.
  final bool markedWatched;

  /// Treat as watched when within the last ~8% of the runtime.
  bool get finished =>
      markedWatched ||
      (duration.inMilliseconds > 0 &&
          position.inMilliseconds >= duration.inMilliseconds * 0.92);
}

/// Hive-backed per-(sourceId, episodeId) resume positions.
class ResumeStore {
  ResumeStore({String? Function()? currentProfileId})
    : _currentProfileId = currentProfileId;

  final String? Function()? _currentProfileId;
  String get _profileId => _currentProfileId?.call() ?? kDefaultProfileId;

  static const String boxName = 'resume_positions';

  /// Keys deleted here, with when. A second device on the same Wi-Fi that still
  /// holds the old mark would otherwise hand it straight back: a union merge
  /// cannot tell "removed on purpose" from "not seen yet". A tombstone can, and
  /// writing a new position clears the key's tombstone, so watching again
  /// un-deletes.
  static const String deletedBoxName = 'resume_deleted';

  /// Tombstones older than this are dropped: nothing that has not synced in a
  /// month is coming back to argue.
  static const Duration tombstoneTtl = Duration(days: 30);

  static Future<void> init() async {
    if (!Hive.isBoxOpen(boxName)) {
      await openBoxSafely<Map>(boxName);
    }
    if (!Hive.isBoxOpen(deletedBoxName)) {
      await openBoxSafely<Map>(deletedBoxName);
    }
    _pruneTombstones();
  }

  Box<Map> get _box => Hive.box<Map>(boxName);

  Box<Map>? get _deleted =>
      Hive.isBoxOpen(deletedBoxName) ? Hive.box<Map>(deletedBoxName) : null;

  static void _pruneTombstones() {
    if (!Hive.isBoxOpen(deletedBoxName)) return;
    final box = Hive.box<Map>(deletedBoxName);
    final cutoff = DateTime.now().subtract(tombstoneTtl).millisecondsSinceEpoch;
    final stale = [
      for (final key in box.keys)
        if ((box.get(key)?['at'] as num?)?.toInt() case final at?
            when at < cutoff)
          key,
    ];
    if (stale.isEmpty) return;
    box.deleteAll(stale);
  }

  Future<void> _bury(String key) async {
    final box = _deleted;
    if (box == null) return;
    await box.put(key, {'at': DateTime.now().millisecondsSinceEpoch});
  }

  /// Every key this profile has deleted, with when (ms since epoch).
  Map<String, int> deletedSnapshot() {
    final box = _deleted;
    if (box == null) return const {};
    final prefix = profileScopedKey(_profileId, '');
    final out = <String, int>{};
    for (final key in box.keys) {
      if (!'$key'.startsWith(prefix)) continue;
      final at = (box.get(key)?['at'] as num?)?.toInt();
      if (at != null) out['$key'] = at;
    }
    return out;
  }

  /// Takes another device's deletions: latest time per key wins, and a key
  /// deleted on either side is removed here.
  ///
  /// Returns the keys removed, so the caller can drop them from anything it was
  /// about to send back.
  Future<Set<String>> applyDeleted(Map<String, int> remote) async {
    if (remote.isEmpty) return const {};
    final box = _deleted;
    final removed = <String>{};
    for (final e in remote.entries) {
      final mine = (box?.get(e.key)?['at'] as num?)?.toInt();
      if (mine == null || mine < e.value) {
        await box?.put(e.key, {'at': e.value});
      }
      final savedAt = (_box.get(e.key)?['savedAt'] as num?)?.toInt() ?? 0;
      // A mark written after the deletion is newer than it: watching again on
      // this device outranks a delete the other device has not caught up with.
      if (savedAt <= e.value && _box.containsKey(e.key)) {
        await _box.delete(e.key);
        removed.add(e.key);
      }
    }
    return removed;
  }

  // Key includes the SHOW because providers like 4khdhub reuse episode ids
  // ('S1E3', …) across every title — without it, one show's resume position
  // collides with another's.
  String _key(String sourceId, String showId, String episodeId) =>
      profileScopedKey(_profileId, hiveKey('$sourceId::$showId::$episodeId'));

  Future<void> save(
    String sourceId,
    String showId,
    String episodeId,
    Duration position,
    Duration duration,
  ) async {
    if (IncognitoMode.on) return; // incognito: don't remember playback position
    final key = _key(sourceId, showId, episodeId);
    final manuallyWatched = _box.get(key)?['markedWatched'] == true;
    // Watching again is the un-delete: the tombstone goes with the write.
    await _deleted?.delete(key);
    await _box.put(key, {
      'positionMs': position.inMilliseconds,
      'durationMs': duration.inMilliseconds,
      if (manuallyWatched) 'markedWatched': true,
      // When this mark was written, so a deletion from another device can be
      // told apart from a stale one this device has already superseded.
      'savedAt': DateTime.now().millisecondsSinceEpoch,
    });
    // Logged because its ABSENCE is the interesting case. The flush runs from
    // the player's dispose(), so when Android kills the app straight out of
    // picture-in-picture it never happens and the position is silently lost —
    // a complaint that could not be checked in a shared log, because a write
    // that did happen left no more trace than one that did not.
    debugPrint(
      '[resume] saved ${position.inSeconds}s/${duration.inSeconds}s '
      '· $sourceId $episodeId',
    );
  }

  /// Every mark this profile holds, keyed as stored, for syncing to another
  /// device. The key already carries the profile, so a merge must only be done
  /// between devices signed in to the same profile.
  Map<String, Map<String, Object?>> snapshot() => {
    for (final key in _box.keys)
      if (_box.get(key) case final raw?)
        '$key': {
          for (final entry in Map<String, dynamic>.from(raw).entries)
            if (entry.value != null) entry.key: entry.value,
        },
  };

  /// Writes back what [snapshot] returned on another device. Keys not in
  /// [entries] are left alone: a sync merges, it does not replace.
  Future<void> applySnapshot(Map<String, Map<String, Object?>> entries) async {
    if (entries.isEmpty) return;
    // A key this profile deleted does not come back through a merge, whatever
    // the other device still holds. `save` and a manual "watched" are the only
    // ways back in.
    final dead = deletedSnapshot().keys.toSet();
    final live = {
      for (final e in entries.entries)
        if (!dead.contains(e.key)) e.key: Map<String, dynamic>.from(e.value),
    };
    if (live.isEmpty) return;
    await _box.putAll(live);
  }

  ResumeMark? get(String sourceId, String showId, String episodeId) {
    final raw = _box.get(_key(sourceId, showId, episodeId));
    if (raw == null) return null;
    final m = Map<String, dynamic>.from(raw);
    return ResumeMark(
      position: Duration(milliseconds: (m['positionMs'] as num?)?.toInt() ?? 0),
      duration: Duration(milliseconds: (m['durationMs'] as num?)?.toInt() ?? 0),
      // Absent on every mark written before this existed, which is the whole
      // point of defaulting it: an old mark keeps being judged by position.
      markedWatched: m['markedWatched'] == true,
    );
  }

  /// Mark an episode watched (or not) by hand, from the episode list.
  ///
  /// Unmarking drops the row entirely rather than clearing the flag: "not
  /// watched" and "watched 4 minutes in" are different states, and keeping a
  /// stale position would leave the episode showing a progress bar it no
  /// longer deserves.
  Future<void> setWatched(
    String sourceId,
    String showId,
    String episodeId, {
    required bool watched,
  }) async {
    final key = _key(sourceId, showId, episodeId);
    if (!watched) {
      await _box.delete(key);
      await _bury(key);
      return;
    }
    await _deleted?.delete(key);
    final raw = _box.get(key);
    final m = raw == null
        ? <String, dynamic>{}
        : Map<String, dynamic>.from(raw);
    await _box.put(key, {
      // Position and duration are left as they were — a half-watched episode
      // marked watched keeps its real numbers, so unmarking it later doesn't
      // invent a position it never had.
      'positionMs': (m['positionMs'] as num?)?.toInt() ?? 0,
      'durationMs': (m['durationMs'] as num?)?.toInt() ?? 0,
      'markedWatched': true,
    });
  }
}
