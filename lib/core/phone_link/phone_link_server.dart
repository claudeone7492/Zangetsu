import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../pair/pair_protocol.dart';
import 'phone_link_page.dart';
import 'phone_link_setting.dart';

/// The fixed port the TV serves its phone page on. A phone that was told the
/// address once can keep it; a collision falls back to any port, and the screen
/// always shows the one in use.
const int kPhoneLinkPort = 46010;

/// Serves the "edit on your phone" page to the local network, and takes the
/// changes it sends.
///
/// The TV is the server because it is the device with the settings; the phone
/// only needs a browser. Nothing leaves the Wi-Fi: the page, the values and the
/// writes all travel over the same connection, and there is no account and no
/// cloud in the path.
///
/// The six-digit code is the whole of the authorisation. It is shown on the TV
/// and never broadcast, every request carries it in [kCodeHeader], and after
/// [maxWrongCodes] refusals inside [wrongCodeWindow] the door shuts for
/// [lockoutFor] — a code shouted across a room is worth little to someone
/// guessing at it.
class PhoneLinkServer {
  PhoneLinkServer({
    required this.settings,
    required this.deviceName,
    Random? random,
    this.port = kPhoneLinkPort,
  }) : code = generatePairCode(random);

  static const String kCodeHeader = 'x-link-code';

  /// Wrong codes allowed inside [wrongCodeWindow] before [lockoutFor] applies.
  static const int maxWrongCodes = 5;
  static const Duration wrongCodeWindow = Duration(minutes: 1);
  static const Duration lockoutFor = Duration(minutes: 1);

  /// How recently a phone must have called to count as connected.
  static const Duration phoneSeenFor = Duration(seconds: 30);

  final List<PhoneLinkSetting> settings;
  final String deviceName;
  final String code;

  /// Kept for the fixed port; a taken port falls back to any free one.
  final int port;

  /// The last change a phone made, in words, for the TV's screen.
  final ValueNotifier<String?> lastChange = ValueNotifier<String?>(null);

  /// Bumped on every write, so a page can tell that its own poll is fresh.
  final ValueNotifier<int> revision = ValueNotifier<int>(0);

  /// Whether the server is up.
  final ValueNotifier<bool> running = ValueNotifier<bool>(false);

  /// Whether a phone has talked to it in the last [phoneSeenFor].
  final ValueNotifier<bool> phoneConnected = ValueNotifier<bool>(false);

  final List<DateTime> _wrong = [];
  HttpServer? _server;
  DateTime? _lockedUntil;
  DateTime? _lastSeen;
  Timer? _presence;

  /// The port actually bound, or [port] before [start].
  int get boundPort => _server?.port ?? port;

  /// Every address a phone on the same network can reach, loopback last.
  static Future<List<String>> addresses({int? onPort}) async {
    final held = <String>[];
    try {
      final interfaces = await NetworkInterface.list(
        type: InternetAddressType.IPv4,
        includeLoopback: false,
      );
      for (final interface in interfaces) {
        for (final address in interface.addresses) {
          if (address.isLoopback) continue;
          held.add(onPort == null ? address.address : 'http://${address.address}:$onPort');
        }
      }
    } catch (_) {
      // No interface list (or no permission): the screen still shows the port,
      // and a phone that knows the address can type it.
    }
    if (onPort != null) held.add('http://127.0.0.1:$onPort');
    return held;
  }

  Future<void> start() async {
    if (_server != null) return;
    HttpServer server;
    try {
      server = await HttpServer.bind(InternetAddress.anyIPv4, port);
    } on SocketException {
      server = await HttpServer.bind(InternetAddress.anyIPv4, 0);
    }
    _server = server;
    server.listen(_handle, onError: (Object _) {});
    running.value = true;
    _presence = Timer.periodic(const Duration(seconds: 5), (_) {
      final seen = _lastSeen;
      phoneConnected.value =
          seen != null && DateTime.now().difference(seen) < phoneSeenFor;
    });
  }

  Future<void> stop() async {
    _presence?.cancel();
    _presence = null;
    phoneConnected.value = false;
    running.value = false;
    final server = _server;
    _server = null;
    try {
      await server?.close(force: true);
    } catch (_) {}
  }

  bool get _locked =>
      _lockedUntil != null && DateTime.now().isBefore(_lockedUntil!);

  /// Whether [given] is this session's code, with the lockout applied.
  bool _authorised(String? given) {
    if (_locked) return false;
    if (given != null && pairCodeMatches(code, given)) {
      _wrong.clear();
      _lastSeen = DateTime.now();
      return true;
    }
    final now = DateTime.now();
    _wrong.removeWhere((at) => now.difference(at) > wrongCodeWindow);
    _wrong.add(now);
    if (_wrong.length >= maxWrongCodes) {
      _lockedUntil = now.add(lockoutFor);
      _wrong.clear();
    }
    return false;
  }

  Future<void> _handle(HttpRequest request) async {
    final response = request.response;
    try {
      final path = request.uri.path;
      if (request.method == 'GET' && (path == '/' || path == '/index.html')) {
        response.headers.contentType = ContentType.html;
        response.write(phoneLinkPage(deviceName));
        await response.close();
        return;
      }
      if (!path.startsWith('/api/')) {
        await _close(response, HttpStatus.notFound, {'error': 'no such page'});
        return;
      }
      if (_locked) {
        await _close(response, HttpStatus.tooManyRequests, {
          'error': 'too many wrong codes, wait a minute',
        });
        return;
      }
      if (!_authorised(request.headers.value(kCodeHeader))) {
        await _close(response, HttpStatus.forbidden, {
          'error': 'wrong or missing code',
        });
        return;
      }

      switch (path) {
        case '/api/state':
          await _close(response, HttpStatus.ok, _state());
        case '/api/set':
          await _set(request, response);
        case '/api/bundle':
          await _close(response, HttpStatus.ok, _bundle());
        default:
          await _close(response, HttpStatus.notFound, {'error': 'no such page'});
      }
    } catch (e) {
      debugPrint('[phone-link] request failed: $e');
      try {
        await _close(response, HttpStatus.internalServerError, {
          'error': 'could not read that',
        });
      } catch (_) {}
    }
  }

  Map<String, Object?> _state() => {
    'device': deviceName,
    'revision': revision.value,
    'settings': [for (final s in settings) s.toJson()],
    if (lastChange.value != null) 'lastChange': lastChange.value,
  };

  Map<String, Object?> _bundle() => {
    ...PhoneLinkBundle.of(deviceName, settings).toJson(),
    'revision': revision.value,
  };

  Future<void> _set(HttpRequest request, HttpResponse response) async {
    final body = await utf8.decodeStream(request).timeout(
      const Duration(seconds: 5),
    );
    if (body.length > 64 * 1024) {
      await _close(response, HttpStatus.badRequest, {'error': 'too large'});
      return;
    }
    final Object? raw;
    try {
      raw = jsonDecode(body);
    } catch (_) {
      await _close(response, HttpStatus.badRequest, {'error': 'not JSON'});
      return;
    }
    if (raw is! Map) {
      await _close(response, HttpStatus.badRequest, {'error': 'not an object'});
      return;
    }
    final id = '${raw['id'] ?? ''}';
    PhoneLinkSetting? setting;
    for (final s in settings) {
      if (s.id == id) setting = s;
    }
    if (setting == null) {
      await _close(response, HttpStatus.notFound, {'error': 'no such setting'});
      return;
    }
    final String value;
    try {
      value = setting.normalise(raw['value']);
    } on PhoneLinkValueError catch (e) {
      await _close(response, HttpStatus.badRequest, {'error': e.message});
      return;
    }
    await setting.write(value);
    revision.value++;
    lastChange.value = '${setting.label}: ${_spoken(setting, value)}';
    await _close(response, HttpStatus.ok, {
      'ok': true,
      'revision': revision.value,
      'setting': setting.toJson(),
      'lastChange': lastChange.value,
    });
  }

  /// A value as the TV should say it back ("on", not "true").
  static String _spoken(PhoneLinkSetting setting, String value) =>
      switch (setting.kind) {
        PhoneLinkKind.toggle => value == 'true' ? 'on' : 'off',
        _ => value,
      };

  Future<void> _close(
    HttpResponse response,
    int status,
    Map<String, Object?> body,
  ) async {
    response.statusCode = status;
    response.headers.contentType = ContentType.json;
    response.write(jsonEncode(body));
    await response.close();
  }
}
