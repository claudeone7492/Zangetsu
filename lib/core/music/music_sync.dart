import 'package:flutter/foundation.dart';

/// One kind of device state (likes, playlists, history) that can be mirrored to
/// an account.
///
/// Ported from VyseTV's `AccountSync`; Zangetsu has no account-sync backend for
/// music yet, so nothing consumes these sources, but the library keeps
/// publishing them so the seam can be wired without touching the port.
class SyncSource {
  const SyncSource({
    required this.kind,
    required this.snapshot,
    required this.apply,
    required this.changes,
    this.timeOf,
    this.remoteWinsFirst = false,
    this.merge,
  });

  final String kind;
  final Future<Map<String, Map<String, dynamic>>> Function() snapshot;
  final Future<void> Function(String key, Map<String, dynamic>? data) apply;
  final Listenable changes;
  final int? Function(Map<String, dynamic> data)? timeOf;
  final bool remoteWinsFirst;
  final Map<String, dynamic> Function(
    Map<String, dynamic> local,
    Map<String, dynamic> remote,
  )?
  merge;
}
