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
