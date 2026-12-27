import '../../core/backup/backup_cloud.dart';
import '../../core/playback/resume_store.dart';
import 'sync_kind.dart';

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
    this.byKind = const {},
  });

  /// Marks this device did not have.
  final int pulled;

  /// Marks this device had and the cloud did not.
  final int pushed;

  /// Marks both sides had where one side was further in.
  final int merged;

  /// The cloud could not be reached, or refused; nothing changed.
  final bool failed;

  /// Per kind, how many keys the sync moved — "settings" pulled 3, and so on.
  /// [pulled], [pushed] and [merged] are the totals across these.
  final Map<String, int> byKind;

  int get touched => pulled + pushed + merged;

  static const offline = SyncReport(
    pulled: 0,
    pushed: 0,
    merged: 0,
    failed: true,
  );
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
    List<SyncKind> kinds = const [],
    SyncBaseStore? baseStore,
  }) : _resume = resume,
       _transport = transport,
       _userId = userId,
       _kinds = kinds,
       _base = baseStore ?? SyncBaseStore();

  static const bundleKey = 'resume';
  static const payloadVersion = 1;

  final ResumeStore _resume;
  final SyncTransport _transport;
  final String? Function()? _userId;
  final List<SyncKind> _kinds;
  final SyncBaseStore _base;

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
    var pushed = local.keys.where((k) => !theirs.containsKey(k)).length;

    final byKind = <String, int>{};
    final bases = <String, Map<String, Object?>>{};
    try {
      await _resume.applySnapshot({
        for (final e in merged.entries)
          if (!sameEntry(local[e.key], e.value)) e.key: e.value,
      });
      var payload = _payload(remote, merged);
      for (final kind in _kinds) {
        final outcome = await _runKind(kind, payload);
        byKind[kind.id] = outcome.touched;
        bases[kind.id] = outcome.values;
        payload = _writeKind(payload, kind.id, outcome.values);
        pulled += outcome.pulled;
        pushed += outcome.pushed;
        mergedCount += outcome.merged;
      }
      await _transport.upload(user, payload);
    } catch (_) {
      return SyncReport.offline;
    }
    for (final e in bases.entries) {
      await _base.write(e.key, e.value);
    }

    return SyncReport(
      pulled: pulled,
      pushed: pushed,
      merged: mergedCount,
      byKind: byKind,
    );
  }

  /// Brings one kind into step. [payload] is the account's copy as it stands,
  /// already carrying the resume merge, so a kind that resolves against it sees
  /// what the other device actually has.
  Future<MergeOutcome> _runKind(
    SyncKind kind,
    Map<String, dynamic> payload,
  ) async {
    final base = await _base.read(kind.id);
    final local = await kind.snapshot();
    final remote = _entriesOfKind(payload, kind.id);
    final resolve = kind.resolve;
    final MergeOutcome outcome;
    if (resolve == null) {
      outcome = threeWayMerge(base, local, remote);
    } else {
      final values = await resolve(base, local, remote);
      var moved = 0;
      for (final key in <String>{...local.keys, ...values.keys}) {
        if (!local.containsKey(key) ||
            !values.containsKey(key) ||
            !SyncValues.same(local[key], values[key])) {
          moved++;
        }
      }
      outcome = MergeOutcome(values, merged: moved);
    }
    for (final entry in outcome.values.entries) {
      final mine = local[entry.key];
      final had = local.containsKey(entry.key);
      if (had == outcome.values.containsKey(entry.key) &&
          SyncValues.same(mine, entry.value)) {
        continue;
      }
      await kind.apply(entry.key, entry.value);
    }
    // A key the merge dropped has to go from the device as well.
    for (final key in local.keys) {
      if (outcome.values.containsKey(key)) continue;
      await kind.apply(key, null);
    }
    return outcome;
  }

  static Map<String, Object?> _entriesOfKind(
    Map<String, dynamic> payload,
    String kind,
  ) {
    final bundles = payload['bundles'];
    if (bundles is! Map) return const {};
    final bundle = bundles[kind];
    if (bundle is! Map) return const {};
    final entries = bundle['entries'];
    if (entries is! Map) return const {};
    return {for (final e in entries.entries) '${e.key}': e.value};
  }

  static Map<String, dynamic> _writeKind(
    Map<String, dynamic> payload,
    String kind,
    Map<String, Object?> values,
  ) {
    final next = <String, dynamic>{...payload};
    final bundles = <String, dynamic>{
      if (next['bundles'] case final Map<dynamic, dynamic> existing)
        for (final e in existing.entries) '${e.key}': e.value,
    };
    bundles[kind] = {'entries': values};
    next['bundles'] = bundles;
    next['updatedAt'] = DateTime.now().toUtc().toIso8601String();
    return next;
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

  static bool sameEntry(Map<String, Object?>? a, Map<String, Object?>? b) {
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
