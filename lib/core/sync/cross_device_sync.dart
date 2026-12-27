import '../../core/backup/backup_cloud.dart';
import '../../core/playback/resume_store.dart';

/// What a device keeps in the cloud for the account, and how a merge reaches
/// it. The app's implementation is [CloudSyncTransport]; tests supply their own.
abstract interface class SyncTransport {
  /// The account's stored payload, or null when nothing has been saved yet.
  Future<Map<String, dynamic>?> download(String userId);

  Future<void> upload(String userId, Map<String, dynamic> payload);
}

/// The account's backup row, reused as the sync carrier.
///
/// Sync does not get its own table: the `backups` row already exists per
/// account, and its payload is a JSON bundle map, so a `resume` bundle slots in
/// beside the ones the backup screen writes without disturbing them.
class CloudSyncTransport implements SyncTransport {
  CloudSyncTransport(this._cloud);

  final BackupCloud _cloud;

  @override
  Future<Map<String, dynamic>?> download(String userId) =>
      _cloud.download(userId);

  @override
  Future<void> upload(String userId, Map<String, dynamic> payload) =>
      _cloud.upload(userId, payload);
}

/// What one sync did, for the sentence the screen shows afterwards.
class SyncReport {
  const SyncReport({
    required this.pulled,
    required this.pushed,
    required this.merged,
    this.failed = false,
  });

  /// Marks this device did not have.
  final int pulled;

  /// Marks this device had and the cloud did not.
  final int pushed;

  /// Marks both sides had where one side was further in.
  final int merged;

  /// The cloud could not be reached, or refused; nothing changed.
  final bool failed;

  int get touched => pulled + pushed + merged;

  static const offline = SyncReport(pulled: 0, pushed: 0, merged: 0, failed: true);
}

/// Keeps playback positions the same on every device the account signs in on.
///
/// A merge, never a replace: for each episode the further-along mark wins, and
/// a hand-set "watched" flag survives either side. That rule is what makes it
/// safe to run without asking — two devices that watched different shows both
/// end up with both shows, and the one you watched more of keeps its position.
class CrossDeviceSync {
  CrossDeviceSync({
    required ResumeStore resume,
    required SyncTransport transport,
    String? Function()? userId,
  }) : _resume = resume,
       _transport = transport,
       _userId = userId;

  static const bundleKey = 'resume';
  static const payloadVersion = 1;

  final ResumeStore _resume;
  final SyncTransport _transport;
  final String? Function()? _userId;

  Future<SyncReport> sync() async {
    final user = _userId?.call();
    if (user == null || user.isEmpty) return SyncReport.offline;

    Map<String, dynamic>? remote;
    try {
      remote = await _transport.download(user);
    } catch (_) {
      return SyncReport.offline;
    }

    final local = _resume.snapshot();
    final theirs = _entriesOf(remote);
    final merged = merge(local, theirs);

    var pulled = 0;
    var mergedCount = 0;
    for (final entry in merged.entries) {
      final mine = local[entry.key];
      if (mine == null) {
        pulled++;
      } else if (!sameEntry(mine, entry.value)) {
        mergedCount++;
      }
    }
    final pushed = local.keys.where((k) => !theirs.containsKey(k)).length;

    try {
      await _resume.applySnapshot({
        for (final e in merged.entries)
          if (!sameEntry(local[e.key], e.value)) e.key: e.value,
      });
      await _transport.upload(user, _payload(remote, merged));
    } catch (_) {
      return SyncReport.offline;
    }

    return SyncReport(pulled: pulled, pushed: pushed, merged: mergedCount);
  }

  /// The merge rule, exposed for the tests that pin it down.
  static Map<String, Map<String, Object?>> merge(
    Map<String, Map<String, Object?>> local,
    Map<String, Map<String, Object?>> remote,
  ) {
    final out = <String, Map<String, Object?>>{
      for (final e in remote.entries) e.key: {...e.value},
    };
    for (final e in local.entries) {
      final mine = e.value;
      final theirs = out[e.key];
      out[e.key] = theirs == null ? {...mine} : _further(mine, theirs);
    }
    return out;
  }

  static Map<String, Object?> _further(
    Map<String, Object?> a,
    Map<String, Object?> b,
  ) {
    final posA = _int(a['positionMs']);
    final posB = _int(b['positionMs']);
    final base = posA >= posB ? {...a} : {...b};
    final durA = _int(a['durationMs']);
    final durB = _int(b['durationMs']);
    base['durationMs'] = durA >= durB ? durA : durB;
    base['positionMs'] = posA >= posB ? posA : posB;
    // A hand-set flag is explicit intent, so it outranks a playback position.
    if (a['markedWatched'] == true || b['markedWatched'] == true) {
      base['markedWatched'] = true;
    }
    return base;
  }

  static bool sameEntry(
    Map<String, Object?>? a,
    Map<String, Object?>? b,
  ) {
    if (a == null || b == null) return a == b;
    return _int(a['positionMs']) == _int(b['positionMs']) &&
        _int(a['durationMs']) == _int(b['durationMs']) &&
        (a['markedWatched'] == true) == (b['markedWatched'] == true);
  }

  static int _int(Object? value) => (value as num?)?.toInt() ?? 0;

  static Map<String, Map<String, Object?>> _entriesOf(
    Map<String, dynamic>? payload,
  ) {
    final bundles = payload?['bundles'];
    if (bundles is! Map) return const {};
    final resume = bundles[bundleKey];
    if (resume is! Map) return const {};
    final entries = resume['entries'];
    if (entries is! Map) return const {};
    final out = <String, Map<String, Object?>>{};
    for (final e in entries.entries) {
      final key = '${e.key}';
      final value = e.value;
      if (value is Map) out[key] = Map<String, Object?>.from(value);
    }
    return out;
  }

  /// Writes the merged entries back into the payload, keeping every other
  /// bundle exactly as the backup screen left it.
  Map<String, dynamic> _payload(
    Map<String, dynamic>? remote,
    Map<String, Map<String, Object?>> entries,
  ) {
    final next = <String, dynamic>{...(remote ?? const <String, dynamic>{})};
    next['version'] = payloadVersion;
    final bundles = <String, dynamic>{
      if (next['bundles'] case final Map<dynamic, dynamic> existing)
        for (final e in existing.entries) '${e.key}': e.value,
    };
    bundles[bundleKey] = {'entries': entries};
    next['bundles'] = bundles;
    next['updatedAt'] = DateTime.now().toUtc().toIso8601String();
    return next;
  }
}
