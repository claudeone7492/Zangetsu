import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'febbox.dart';
import 'ported_source_settings.dart';

/// A FebBox account on this device: its "ui" cookie, in the system keychain.
///
/// This is the other half of the MovieBox catalogue (VyseTV ships it as
/// `febbox_account.dart`): Showbox's app API finds the title and names a FebBox
/// share, and the account's cookie is what turns that share into file sizes.
/// Without this class the ported [febbox] scraper could never pass its
/// `febboxReady()` gate — the source was present and permanently asleep.
class FebBox {
  FebBox._();

  static const _storage = FlutterSecureStorage();
  static const _key = 'febbox.ui';

  /// A token is saved on this device.
  static final signedIn = ValueNotifier<bool>(false);

  /// Whose it is, once FebBox has said so this session. Null before that.
  static final user = ValueNotifier<FebBoxUser?>(null);

  /// Reads the saved token as the app starts. Never throws: a keychain that is
  /// unavailable (widget tests, an odd device) leaves FebBox simply not signed in.
  static Future<void> initialize() async {
    try {
      final v = await _storage.read(key: _key);
      if (v != null && v.isNotEmpty) febboxToken = v;
    } catch (_) {}
    signedIn.value = febboxReady();
  }

  /// Checks [raw] with FebBox and keeps it when FebBox takes it. Null when the
  /// token is refused (nothing changes then); throws when FebBox can't be reached.
  static Future<FebBoxUser?> signIn(String raw) async {
    final token = febboxTidy(raw);
    if (token.isEmpty) return null;
    final who = await febboxUser(token);
    if (who == null) return null;
    febboxToken = token;
    try {
      await _storage.write(key: _key, value: token);
    } catch (_) {}
    user.value = who;
    signedIn.value = true;
    await PortedSourceSettings.instance.setEnabled('febbox', true);
    return who;
  }

  /// Asks FebBox whose the saved token is. Null when it no longer takes it.
  static Future<FebBoxUser?> check() async {
    final t = febboxToken;
    if (t == null || t.isEmpty) return null;
    final who = await febboxUser(t);
    if (febboxToken == t) user.value = who;
    return who;
  }

  /// Forgets the token. The source stays where it was put, and is skipped.
  static Future<void> signOut() async {
    febboxToken = null;
    try {
      await _storage.delete(key: _key);
    } catch (_) {}
    user.value = null;
    signedIn.value = false;
  }

  /// The saved token, for settings backup.
  static Future<String?> exportTokenForBackup() async {
    final t = febboxToken?.trim();
    if (t != null && t.isNotEmpty) return t;
    try {
      final v = await _storage.read(key: _key);
      return (v != null && v.trim().isNotEmpty) ? v.trim() : null;
    } catch (_) {
      return null;
    }
  }

  /// Puts a backed-up token back without a live check.
  static Future<void> restoreTokenFromBackup(String? raw) async {
    final clean = raw == null ? '' : febboxTidy(raw);
    if (clean.isEmpty) return signOut();
    febboxToken = clean;
    try {
      await _storage.write(key: _key, value: clean);
    } catch (_) {}
    signedIn.value = febboxReady();
  }
}
