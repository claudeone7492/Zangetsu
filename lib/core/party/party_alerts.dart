import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Party's sounds, as the moments worth a noise: a message, someone arriving
/// or leaving a room, and you joining or leaving one.
///
/// VyseTV ships a family of recorded mallet tones; this app has no sound assets,
/// so each moment maps to the platform's own tone instead. The interesting part
/// of the port is the policy, not the waveform.
enum PartySound { message, join, leave, connect, disconnect }

/// Who never makes a noise, whatever they send.
///
/// Stored by profile id rather than friend code: messages carry an id, and a
/// muted person stays muted after a re-pair. Their messages still arrive and
/// still count — mute is about sound, not about blocking.
abstract final class PartyMutes {
  static const _key = 'party.muted';

  static final muted = ValueNotifier<Set<String>>(<String>{});

  static bool has(String? id) => id != null && muted.value.contains(id);

  static Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    muted.value = (prefs.getStringList(_key) ?? const []).toSet();
  }

  static Future<void> toggle(String id) async {
    final next = {...muted.value};
    if (!next.remove(id)) next.add(id);
    muted.value = next;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_key, next.toList());
  }
}

/// Decides whether Party may make a noise, and makes it through
/// [SystemSound] so nothing has to be shipped with the app.
///
/// Three things keep it quiet: mute, Do not disturb, and having the
/// conversation on screen already. Each is a separate switch because they are
/// separate intents — silencing one person is not the same as silencing the app.
abstract final class PartyAlerts {
  static const _dndKey = 'party.alerts.dnd';

  /// Played by whoever owns the audio channel; swapped in tests so the policy
  /// can be checked without a platform channel.
  static Future<void> Function(PartySound sound) player = _playSystemTone;

  /// Do not disturb: nothing at all, from anyone.
  static final ValueNotifier<bool> dnd = ValueNotifier<bool>(false);

  /// Chat screens currently on screen. A message in a chat you are reading is
  /// not news, so it makes no sound.
  static int openChats = 0;

  static Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    dnd.value = prefs.getBool(_dndKey) ?? false;
    await PartyMutes.load();
  }

  static Future<void> setDnd(bool value) async {
    dnd.value = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_dndKey, value);
  }

  /// Whether [fromId]'s message should make a sound, given whether the
  /// conversation is already on screen.
  static bool shouldAnnounce({
    required String? fromId,
    bool chatVisible = false,
  }) {
    if (dnd.value) return false;
    if (chatVisible || openChats > 0) return false;
    if (PartyMutes.has(fromId)) return false;
    return true;
  }

  /// Announces a moment, honouring mute and Do not disturb. Returns whether it
  /// played, which is what a test (and a caller logging noise) wants to know.
  static Future<bool> announce(
    PartySound sound, {
    String? fromId,
    bool chatVisible = false,
  }) async {
    if (sound == PartySound.message &&
        !shouldAnnounce(fromId: fromId, chatVisible: chatVisible)) {
      return false;
    }
    // Arrivals and departures are room events, not one person's doing: a muted
    // friend coming in still gets a tone, but Do not disturb silences all.
    if (sound != PartySound.message && dnd.value) return false;
    await player(sound);
    return true;
  }

  static Future<void> _playSystemTone(PartySound sound) async {
    try {
      await SystemSound.play(
        sound == PartySound.message
            ? SystemSoundType.alert
            : SystemSoundType.click,
      );
    } catch (_) {
      // A platform without tones is not a reason to fail the message.
    }
  }
}
