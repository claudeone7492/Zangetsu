import 'dart:async';

import 'package:flutter/foundation.dart';

/// One thing plays at a time.
///
/// The player pool hands out more than one player, and more than one screen can
/// hold one — a party lounge watching together while the main player still has
/// the previous episode loaded. Without a single owner, both keep decoding and
/// the viewer hears two soundtracks a second apart.
///
/// Whoever starts calls [claim] first; the previous owner is told to pause.
/// [owner] is what the shell reads when it asks which sound is playing.
///
/// Ported from VyseTV's `audio_focus.dart`. Upstream also asks Android for
/// audio focus over a platform channel; here the rule lives in Dart alone,
/// because the player pool (not the OS) is where the collision starts: the
/// second player never needed the system's permission to decode.
abstract final class AudioFocus {
  static final owner = ValueNotifier<Object?>(null);
  static VoidCallback? _pause;

  static void claim(Object who, VoidCallback pause) {
    if (owner.value != null && !identical(owner.value, who)) _pause?.call();
    owner.value = who;
    _pause = pause;
  }

  /// Safe to call from dispose(): listeners hear about it after the tree is
  /// unlocked, so a widget rebuilding on [owner] never sees a change mid-build.
  static void release(Object who) {
    if (!identical(owner.value, who)) return;
    _pause = null;
    scheduleMicrotask(() {
      if (identical(owner.value, who)) owner.value = null;
    });
  }
}
