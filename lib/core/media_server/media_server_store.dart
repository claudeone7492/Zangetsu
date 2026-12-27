import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'jellyfin_client.dart';
import 'media_server_api.dart';
import 'plex_client.dart';
import 'media_server_models.dart';

/// The servers this install has signed in to, and the device identity they were
/// signed in with.
///
/// The list lives in the keychain beside the Usenet credentials: every entry
/// carries an access token, and a token in plain preferences would be readable
/// by anything on the device that can read the app's data.
class MediaServerStore {
  MediaServerStore._();

  static const _storage = FlutterSecureStorage(
    mOptions: MacOsOptions(usesDataProtectionKeychain: false),
  );
  static const _key = 'media.servers.v1';
  static const _deviceKey = 'media.server.deviceId';

  /// What Settings → Media servers holds now.
  static final servers = ValueNotifier<List<MediaServer>>(const []);

  /// False until [load] has read the keychain, so the UI can tell "none added"
  /// from "not read yet".
  static bool loaded = false;

  /// The keychain refused to be read: the list below is not what is stored.
  static bool unreadable = false;

  static String? _deviceId;

  /// This install's identity, made once and kept in preferences. Jellyfin ties
  /// a session to it, so a new id would orphan the token on every launch.
  static Future<String> deviceId() async {
    if (_deviceId case final id?) return id;
    try {
      final prefs = await SharedPreferences.getInstance();
      final kept = prefs.getString(_deviceKey);
      if (kept != null && kept.isNotEmpty) return _deviceId = kept;
      final made = _uuid();
      await prefs.setString(_deviceKey, made);
      return _deviceId = made;
    } catch (_) {
      // No preferences plugin (tests, headless): a per-run id is enough.
      return _deviceId = _uuid();
    }
  }

  static String _uuid() {
    final r = Random.secure();
    final b = List<int>.generate(16, (_) => r.nextInt(256));
    b[6] = (b[6] & 0x0f) | 0x40;
    b[8] = (b[8] & 0x3f) | 0x80;
    String hex(int from, int to) =>
        b.sublist(from, to).map((x) => x.toRadixString(16).padLeft(2, '0')).join();
    return '${hex(0, 4)}-${hex(4, 6)}-${hex(6, 8)}-${hex(8, 10)}-${hex(10, 16)}';
  }

  static Future<void> load() async {
    try {
      final raw = await _storage.read(key: _key);
      if (raw != null && raw.isNotEmpty) {
        final list = jsonDecode(raw) as List<Object?>;
        servers.value = [
          for (final entry in list)
            if (entry is Map<String, Object?>) ?MediaServer.fromJson(entry),
        ];
      }
      unreadable = false;
    } catch (_) {
      unreadable = true;
    }
    loaded = true;
  }

  /// Saves [next] and makes it current. Answers the problem to show the user,
  /// or null when it stuck.
  static Future<String?> save(List<MediaServer> next) async {
    servers.value = List.unmodifiable(next);
    try {
      await _storage.write(
        key: _key,
        value: jsonEncode([for (final s in next) s.toJson()]),
      );
    } catch (_) {
      return "Saved for now, but the keychain didn't take it: it will be gone "
          'after a restart.';
    }
    return null;
  }

  static Future<String?> add(MediaServer server) async {
    final next = [
      for (final s in servers.value)
        if (s.id != server.id) s,
      server,
    ];
    return save(next);
  }

  static Future<String?> remove(String id) async =>
      save([for (final s in servers.value) if (s.id != id) s]);

  /// Signs in, adds the result and answers it. Throws [MediaServerException]
  /// with a sentence the screen can show.
  static Future<MediaServer> connect({
    required String url,
    required String username,
    required String password,
  }) async {
    final server = await JellyfinClient.signIn(
      url: url,
      username: username,
      password: password,
      deviceId: await deviceId(),
    );
    await add(server);
    return server;
  }

  /// Stores a Plex server once its PIN has been approved. Plex's token is an
  /// account token rather than a per-server one, so it is kept as-is.
  static Future<MediaServer> addPlex({
    required String name,
    required String url,
    required String token,
  }) async {
    final server = MediaServer(
      id: url,
      kind: MediaServerKind.plex,
      name: name,
      url: url,
      userId: '',
      userName: '',
      token: token,
    );
    await add(server);
    return server;
  }

  /// A client for [server], signed in with its token.
  static MediaServerApi clientFor(MediaServer server) =>
      server.kind == MediaServerKind.plex
      ? PlexClient(
          deviceId: _deviceId ?? '',
          serverUrl: server.url,
          token: server.token,
        )
      : JellyfinClient(
    baseUrl: server.url,
    deviceId: _deviceId ?? '',
    token: server.token,
  );

  @visibleForTesting
  static void reset() {
    servers.value = const [];
    loaded = false;
    unreadable = false;
    _deviceId = null;
  }
}
