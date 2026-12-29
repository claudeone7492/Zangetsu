import 'dart:async';

import 'package:flutter/foundation.dart';

import '../device/device_fingerprint.dart';
import '../playback/resume_store.dart';
import '../supabase/supabase_service.dart';
import 'lan_bubble.dart';
import 'lan_payload.dart';
import 'lan_prefs.dart';

/// Owns the LAN bubble for the running app: starts it when someone is signed in
/// and the setting is on, stops it when either changes, and never lets a
/// network problem reach a screen.
class LanSync {
  LanSync({this.bubblePort = LanBubble.defaultPort});

  /// Injected in tests so two instances on one machine do not fight for a port.
  final int bubblePort;

  LanBubble? _bubble;
  String? _for;

  static LanSync? instance;

  /// Where a screen reads what to show (peers, last exchange).
  ValueListenable<LanBubbleState> get state =>
      _bubble?.state ?? ValueNotifier<LanBubbleState>(const LanBubbleState());

  bool get running => _bubble != null;

  /// Starts for [accountId] if it is not already running for that account, and
  /// stops it if the account is gone or the setting is off.
  Future<void> apply({String? accountId}) async {
    if (accountId == null || !LanPrefs.enabled) {
      await stop();
      return;
    }
    if (_bubble != null && _for == accountId) return;
    await stop();
    final bubble = LanBubble(
      accountId: accountId,
      payload: LanPayload(resume: ResumeStore()),
      // The fingerprint is what the account already uses to tell devices
      // apart, so the bubble's peers line up with the device list.
      deviceId: await DeviceFingerprint.value(),
      name: 'This device',
      port: bubblePort,
    );
    try {
      await bubble.start();
      _bubble = bubble;
      _for = accountId;
      // Devices typed in earlier come back before the first tick, so a network
      // that drops broadcast is still a network that syncs.
      for (final endpoint in LanPrefs.manualPeers) {
        final uri = LanSync.parseEndpoint(endpoint);
        if (uri != null) bubble.addPeer(uri, name: endpoint, manual: true);
      }
      await bubble.syncNow();
    } catch (_) {
      // A port taken by something else is not worth a dialog: positions still
      // travel through the account when the network allows it.
      await bubble.stop();
    }
  }

  Future<void> stop() async {
    final bubble = _bubble;
    _bubble = null;
    _for = null;
    await bubble?.stop();
  }

  /// Ask for an exchange now — after a pause, or when Settings is opened.
  Future<void> nudge() async => _bubble?.syncNow();

  /// The devices this device is talking to, for a screen to draw.
  List<LanDevice> get devices => state.value.devices;

  /// Adds a device by `host:port` (also `http://host:port`), and syncs with it
  /// straight away. Returns the parsed address, or null when it is not one.
  Future<Uri?> addDevice(String raw) async {
    final uri = LanSync.parseEndpoint(raw);
    final bubble = _bubble;
    if (uri == null || bubble == null) return null;
    await LanPrefs.addManualPeer(uri.authority);
    bubble.addPeer(uri, name: uri.authority, manual: true);
    await bubble.syncNow();
    return uri;
  }

  /// Forgets a device the viewer added by hand. One heard on the beacon is
  /// not forgettable: it comes back by itself.
  Future<void> forgetDevice(LanDevice device) async {
    if (!device.manual) return;
    await LanPrefs.removeManualPeer(device.endpoint);
    _bubble?.removePeer(device.id);
  }

  /// Reads `host:port`, `host` (the bubble's default port), `http://host:port`
  /// or `http://host:port/api/bubble`. Null for anything else.
  static Uri? parseEndpoint(String raw) {
    var s = raw.trim();
    if (s.isEmpty) return null;
    if (!s.contains('://')) s = 'http://$s';
    final uri = Uri.tryParse(s);
    if (uri == null || uri.host.isEmpty) return null;
    if (uri.scheme != 'http') return null;
    // A name, an IPv4 or an IPv6 literal — anything else (spaces, a pasted
    // sentence) would only be a request that cannot resolve.
    if (!RegExp(r'^[A-Za-z0-9.:\-_]+$').hasMatch(uri.host)) return null;
    // Uri drops a port that equals the scheme's default, so `host:80` would
    // read as "no port given" and quietly become the bubble's own. The port a
    // viewer typed is therefore read from the text, and one the bubble cannot
    // use is refused rather than replaced.
    final written = RegExp(r':(\d+)(?:/|$)').firstMatch(s);
    final port = written == null
        ? LanBubble.defaultPort
        : int.parse(written.group(1)!);
    if (port < 1024 || port > 65535) return null;
    return Uri(scheme: 'http', host: uri.host, port: port);
  }
}

/// Boot hook: read the setting and start the bubble when the app opens signed
/// in. Fire-and-forget; a LAN failure must never delay a launch.
Future<void> startLanSync(SupabaseService auth) async {
  try {
    await LanPrefs.init();
    final sync = LanSync.instance = LanSync();
    await sync.apply(accountId: auth.currentUserId());
  } catch (_) {
    // Headless or test runs have no platform channels for the network; the
    // rest of the app is unaffected.
  }
}
