import 'dart:convert';

import '../backup/library_backup.dart';
import '../backup/settings_backup.dart';
import 'sync_kind.dart';

/// The kinds the account keeps in step, in the order they are offered.
///
/// Only state that already survives a backup file is here: the same codecs the
/// backup screen writes decide what a setting or a library row *is*, so a
/// restored file and a synced device cannot disagree about scope. Tokens and
/// device-specific paths are excluded by those codecs on purpose.
List<SyncKind> standardSyncKinds() => [settingsKind(), libraryKind()];

/// Every preference box the restore path trusts, key by key.
///
/// A preference this device has never touched loses to the account; one the
/// user changed here wins — that is what makes a new device adopt an old one's
/// setup without dragging an old one's changes back over the new one's.
SyncKind settingsKind() => SyncKind(
  id: 'settings',
  snapshot: () async => SettingsBackup().flatten(),
  apply: (key, value) async {
    await SettingsBackup().putFlat(key, value);
  },
);

/// My List, watch history and reading progress, merged by the same rules a
/// restored backup uses: union for lists, the later record for history.
///
/// The whole library is one key because its merge is not per key — it is per
/// box, and re-implementing that here would be a second, divergent opinion.
SyncKind libraryKind() => SyncKind(
  id: 'library',
  snapshot: () async => {'all': LibraryBackup().build()},
  apply: (key, value) async {
    if (value is Map) await LibraryBackup().merge(_map(value));
  },
  resolve: (base, local, remote) async {
    final theirs = remote['all'];
    if (theirs is Map) await LibraryBackup().merge(_map(theirs));
    return {'all': LibraryBackup().build()};
  },
);

Map<String, dynamic> _map(Object raw) {
  // Through JSON so a payload that came back from the account has the same
  // plain types Hive and the merge code expect of a backup file.
  return Map<String, dynamic>.from(jsonDecode(jsonEncode(raw)) as Map);
}
