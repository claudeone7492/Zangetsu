import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The handful of app settings the ported music module reads.
///
/// VyseTV kept these on its `AppSettings` facade; here they live beside the
/// module so the port stays self-contained.
abstract final class AppSettings {
  static const _kMusicAutoplay = 'music_autoplay';

  /// Play the next queued song when one ends.
  static final ValueNotifier<bool> musicAutoplay = ValueNotifier<bool>(true);

  static Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    musicAutoplay.value = prefs.getBool(_kMusicAutoplay) ?? true;
    musicAutoplay.addListener(() async {
      final p = await SharedPreferences.getInstance();
      await p.setBool(_kMusicAutoplay, musicAutoplay.value);
    });
  }
}
