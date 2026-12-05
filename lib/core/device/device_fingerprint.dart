import 'dart:convert';
import 'dart:io' show InternetAddressType, NetworkInterface, Platform;
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../hive/safe_box.dart';

/// Coarse device signals plus the id that survives an uninstall.
@visibleForTesting
class DeviceSignals {
  const DeviceSignals(this.platform, this.model, {this.stableId});

  final String platform;
  final String model;

  /// A value that outlives the install: Android's `ANDROID_ID` (scoped to this
  /// app's signing key, so it survives uninstall, reinstall and "clear data")
  /// or iOS's `identifierForVendor`. Null when the platform exposes nothing
  /// usable.
  final String? stableId;
}

/// Stable per-device identity — the app's account.
///
/// There is no sign-in: the backend keys subscriptions, promo redemptions,
/// profiles and watch stats on this fingerprint, and only the hash ever leaves
/// the device.
///
/// The hash is derived from the platform's stable id ([DeviceSignals.stableId])
/// so that it survives a reinstall: a subscriber who uninstalls keeps their
/// subscription (and its remaining days), and a used trial stays used. That is
/// the point of binding an entitlement to a device rather than an install — the
/// previous per-install salt let an uninstall reset both.
///
/// Android backup and OEM phone-clone tools copy app data, including the Hive
/// box that caches the fingerprint. The stored value is therefore never
/// trusted while the platform can still report a stable id: the current id is
/// hashed again on every launch, so a restored copy on a second phone lands on
/// a new subscription row instead of inheriting the first phone's entitlement.
///
/// A platform with no stable id (web, desktop) still gets a random salt in a
/// Hive box, which is per-install by definition.
class DeviceFingerprint {
  DeviceFingerprint._();

  static const String _boxName = 'device_identity';
  static const String _saltKey = 'salt';
  static const String _fpKey = 'fingerprint';
  static const String _keychainKey = 'zangetsu_device_id';
  static const String _installKey = 'zangetsu_install_id';

  /// Bumped only when the derivation changes in a way that must NOT reuse the
  /// previous value. Part of the hash input, never part of the box key.
  static const String _version = 'v2';

  static String? _cached;
  static String? _cachedInstall;
  static String? _platform;
  static String? _model;
  static DeviceSignals? _signals;

  /// Test seam: replaces the plugin-backed signal lookup.
  @visibleForTesting
  static Future<DeviceSignals> Function()? debugSignals;

  /// Test seam: forgets the memoised value so a fresh derivation can be forced.
  @visibleForTesting
  static void debugReset() {
    _cached = null;
    _cachedInstall = null;
    _platform = null;
    _model = null;
    _signals = null;
  }

  /// The fingerprint, computing and persisting it on first call.
  static Future<String> value() async {
    if (_cached != null) return _cached!;

    final box = await openBoxSafely<dynamic>(_boxName);
    final info = await _loadSignals();
    _platform = info.platform;
    _model = info.model;

    final stable = info.stableId;
    if (stable != null && stable.isNotEmpty) {
      // The device's own stable id is authoritative. A fingerprint restored
      // from another phone's backup must not carry that phone's subscription
      // here, so recompute and overwrite any stored value that disagrees.
      final fp = sha256
          .convert(utf8.encode('zangetsu|$_version|$stable'))
          .toString();
      if (box.get(_fpKey) != fp) await box.put(_fpKey, fp);
      _cached = fp;
      return fp;
    }

    // A phone or tablet without a stable hardware id cannot be told apart from
    // another install, and a per-install salt would hand a fresh identity (and
    // a fresh promo/referral claim) to anyone who clears app data. Fail closed
    // on mobile instead of silently falling back to that weaker identity.
    if (_requiresStableId(info)) {
      throw StateError(
        'Device hardware id unavailable; cannot create a unique device identity.',
      );
    }

    // No stable id (web, desktop): the per-install salt is all we have. A
    // stored fingerprint is this install's identity, so keep it.
    final existing = box.get(_fpKey);
    if (existing is String && existing.isNotEmpty) {
      _cached = existing;
      return existing;
    }

    var salt = box.get(_saltKey);
    if (salt is! String || salt.isEmpty) {
      salt = _randomSalt();
      await box.put(_saltKey, salt);
    }
    final fp = sha256
        .convert(utf8.encode('zangetsu|$salt|${info.platform}|${info.model}'))
        .toString();
    await box.put(_fpKey, fp);
    _cached = fp;
    return fp;
  }

  /// A hash of the platform's stable id, sent with the fingerprint so the
  /// server can reject a fingerprint that was copied to a different device.
  static Future<String?> stableIdHash() async {
    final stable = (await _loadSignals()).stableId;
    if (stable == null || stable.isEmpty) return null;
    return sha256.convert(utf8.encode('zangetsu|device|$stable')).toString();
  }

  /// A random id for this installation.
  ///
  /// This is deliberately separate from the fingerprint: the fingerprint must
  /// survive an uninstall so a subscriber keeps their subscription, while this
  /// id must not. It lives in secure storage, so a clone restored from another
  /// phone's backup gets a new id (the Keystore key that decrypts the value is
  /// not copied). The server uses it to count installs per fingerprint and to
  /// spot two installs active at once.
  static Future<String> installId() async {
    if (_cachedInstall != null) return _cachedInstall!;

    const storage = FlutterSecureStorage(
      iOptions: IOSOptions(
        accessibility: KeychainAccessibility.first_unlock_this_device,
      ),
    );
    try {
      final existing = await storage.read(key: _installKey);
      if (existing != null && existing.length >= 16) {
        _cachedInstall = existing;
        return existing;
      }
      final fresh = _randomSalt();
      await storage.write(key: _installKey, value: fresh);
      _cachedInstall = fresh;
      return fresh;
    } catch (_) {
      // No secure storage (tests, unsupported platform). The Hive salt is a
      // weaker per-install id, but it never drives entitlement.
      final box = await openBoxSafely<dynamic>(_boxName);
      var salt = box.get(_installKey);
      if (salt is! String || salt.isEmpty) {
        salt = _randomSalt();
        await box.put(_installKey, salt);
      }
      _cachedInstall = salt;
      return salt;
    }
  }

  /// A hash of the device's local network interfaces.
  ///
  /// Two phones on the same Wi-Fi usually have different local addresses, and
  /// two phones on mobile data have different carrier addresses. The server
  /// combines this with the public IP/country it sees, so a cloned fingerprint
  /// used on a second phone is visible even when the clone copied app data.
  /// This is an abuse signal, never part of the entitlement fingerprint.
  static Future<String?> networkHash() async {
    try {
      final interfaces = await NetworkInterface.list(
        type: InternetAddressType.IPv4,
        includeLoopback: false,
        includeLinkLocal: false,
      );
      final parts = <String>[];
      for (final interface in interfaces) {
        for (final address in interface.addresses) {
          if (address.isLoopback || address.isLinkLocal) continue;
          parts.add('${interface.name}:${address.address}');
        }
      }
      if (parts.isEmpty) return null;
      parts.sort();
      return sha256
          .convert(utf8.encode('zangetsu|net|${parts.join('|')}'))
          .toString();
    } catch (_) {
      return null;
    }
  }

  /// Platform label reported to the admin console (e.g. `Android 14`, `iOS 18`).
  static String? get platform => _platform;

  /// Human device model reported to the admin console.
  static String? get model => _model;

  /// Populates [platform]/[model] without forcing a fingerprint recompute, for
  /// callers that only need the labels (e.g. a launch-time register call).
  static Future<void> warmSignals() async {
    if (_signals != null) return;
    final info = await _loadSignals();
    _platform = info.platform;
    _model = info.model;
  }

  static Future<DeviceSignals> _loadSignals() async {
    return _signals ??= await (debugSignals ?? _deviceSignals)();
  }

  static bool _requiresStableId(DeviceSignals info) {
    if (!kIsWeb && (Platform.isAndroid || Platform.isIOS || Platform.isMacOS)) {
      return true;
    }
    final platform = info.platform;
    return platform.startsWith('Android') ||
        platform.startsWith('iOS') ||
        platform == 'macOS';
  }

  static String _randomSalt() {
    final r = Random.secure();
    final bytes = List<int>.generate(32, (_) => r.nextInt(256));
    return base64Url.encode(bytes);
  }

  /// iOS keeps Keychain items across an uninstall, unlike Hive. That makes this
  /// id the iOS equivalent of Android's ANDROID_ID: clear-data and reinstall
  /// land on the same subscription row, so a used trial stays used.
  static Future<String?> _keychainStableId() async {
    try {
      const storage = FlutterSecureStorage(
        iOptions: IOSOptions(accessibility: KeychainAccessibility.first_unlock),
      );
      final existing = await storage.read(key: _keychainKey);
      if (existing != null && existing.length >= 16) return existing;

      final fresh = _randomSalt();
      await storage.write(key: _keychainKey, value: fresh);
      return fresh;
    } catch (_) {
      // No Keychain (tests, unsupported platform) — fall back to IDFV.
      return null;
    }
  }

  /// `unknown`, `null` and `0` are what some OEMs return instead of an id;
  /// taking them at face value would collapse every such device onto one row.
  static String? _usableId(String? id) {
    final value = id?.trim();
    if (value == null || value.isEmpty) return null;
    final lower = value.toLowerCase();
    if (lower == 'unknown' || lower == 'null' || lower == '0') return null;
    return value;
  }

  static Future<DeviceSignals> _deviceSignals() async {
    try {
      final plugin = DeviceInfoPlugin();
      if (kIsWeb) return const DeviceSignals('web', 'Web');
      if (Platform.isAndroid) {
        final a = await plugin.androidInfo;
        return DeviceSignals(
          'Android ${a.version.release}',
          '${a.manufacturer} ${a.model}',
          stableId: _usableId(a.id),
        );
      }
      if (Platform.isIOS) {
        final i = await plugin.iosInfo;
        final keychain = await _keychainStableId();
        return DeviceSignals(
          'iOS ${i.systemVersion}',
          i.utsname.machine,
          stableId: keychain ?? _usableId(i.identifierForVendor),
        );
      }
      if (Platform.isMacOS) {
        return DeviceSignals(
          'macOS',
          'Mac',
          stableId: await _keychainStableId(),
        );
      }
      if (Platform.isWindows) return const DeviceSignals('Windows', 'PC');
      if (Platform.isLinux) return const DeviceSignals('Linux', 'PC');
    } catch (_) {
      // No native handler (tests, unsupported platform) — coarse fallback so a
      // fingerprint is still produced.
    }
    return const DeviceSignals('unknown', 'unknown');
  }
}
