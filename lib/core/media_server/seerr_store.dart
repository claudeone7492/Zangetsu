import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'seerr_client.dart';

/// The Overseerr/Jellyseerr instance this install sends requests to, and the
/// API key it sends them with.
///
/// Kept in the keychain beside the media-server tokens: an API key can approve
/// requests and read the instance's whole catalogue, so it does not belong in
/// plain preferences.
class SeerrStore {
  SeerrStore._();

  static const _storage = FlutterSecureStorage(
    mOptions: MacOsOptions(usesDataProtectionKeychain: false),
  );
  static const _key = 'seerr.connection.v1';

  /// What Settings holds now: an empty address means nothing is connected.
  static final address = ValueNotifier<String>('');
  static final hasKey = ValueNotifier<bool>(false);

  /// False until [load] has read the keychain, so the UI can tell "not
  /// connected" from "not read yet".
  static bool loaded = false;

  static String _apiKey = '';

  /// A test's own keychain (the app: the platform's).
  @visibleForTesting
  static FlutterSecureStorage? debugStorage;

  static FlutterSecureStorage get _vault => debugStorage ?? _storage;

  static bool get connected => address.value.isNotEmpty && _apiKey.isNotEmpty;

  /// The client for what is stored, or null when nothing is connected.
  static SeerrClient? get client {
    if (!connected) return null;
    return SeerrClient(baseUrl: address.value, apiKey: _apiKey);
  }

  static Future<void> load() async {
    try {
      final raw = await _vault.read(key: _key);
      if (raw != null && raw.isNotEmpty) {
        final j = jsonDecode(raw);
        if (j is Map) {
          address.value = SeerrClient.normalize('${j['baseUrl'] ?? ''}');
          _apiKey = '${j['apiKey'] ?? ''}';
          hasKey.value = _apiKey.isNotEmpty;
        }
      }
    } catch (_) {
      // An unreadable keychain reads as "nothing connected" — the form is then
      // the way back in, and nothing stale is written over the stored value.
    }
    loaded = true;
  }

  /// Checks the address and key against the instance, then keeps them. Throws
  /// [SeerrException] with the instance's own reason when either is wrong.
  static Future<SeerrClient> connect({
    required String baseUrl,
    required String apiKey,
  }) async {
    final client = SeerrClient(baseUrl: baseUrl, apiKey: apiKey.trim());
    await client.ping();
    await _save(client.baseUrl, client.apiKey);
    return client;
  }

  static Future<void> disconnect() async {
    address.value = '';
    _apiKey = '';
    hasKey.value = false;
    try {
      await _vault.delete(key: _key);
    } catch (_) {}
  }

  static Future<void> _save(String baseUrl, String apiKey) async {
    address.value = baseUrl;
    _apiKey = apiKey;
    hasKey.value = apiKey.isNotEmpty;
    await _vault.write(
      key: _key,
      value: jsonEncode({'baseUrl': baseUrl, 'apiKey': apiKey}),
    );
  }
}
