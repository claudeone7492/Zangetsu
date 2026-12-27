import 'package:flutter/painting.dart';

import '../di/injector.dart';
import '../playback/playback_prefs.dart';
import '../theme/app_font_prefs.dart';
import '../theme/theme_controller.dart';
import 'phone_link_setting.dart';

/// The settings a linked phone may change, bound to the stores that already
/// apply them live.
///
/// Only settings whose store bumps a notifier are here: a phone that changes
/// something must see it happen on the TV in the same second, and a pref that
/// is only read at the next screen open would look broken. Every setter below
/// already repaints the app, which is exactly why these are the ones offered.
List<PhoneLinkSetting> phoneLinkSettings() {
  final prefs = sl<PlaybackPrefs>();
  return [
    PhoneLinkSetting(
      id: 'theme.amoled',
      label: 'Black background',
      kind: PhoneLinkKind.toggle,
      read: () => '${ThemeController.amoled}',
      write: (v) => ThemeController.setAmoled(v == 'true'),
    ),
    PhoneLinkSetting(
      id: 'theme.adaptive',
      label: 'Colours from wallpaper',
      kind: PhoneLinkKind.toggle,
      read: () => '${ThemeController.adaptiveColour}',
      write: (v) => ThemeController.setAdaptiveColour(v == 'true'),
    ),
    PhoneLinkSetting(
      id: 'theme.titleLogo',
      label: 'Show the logo',
      kind: PhoneLinkKind.toggle,
      read: () => '${ThemeController.titleLogo}',
      write: (v) => ThemeController.setTitleLogo(v == 'true'),
    ),
    PhoneLinkSetting(
      id: 'theme.accent',
      label: 'Accent colour',
      kind: PhoneLinkKind.choice,
      choices: [for (final (name, _) in ThemeController.accentPresets) name],
      read: () => _accentName(ThemeController.accent),
      write: (v) => ThemeController.setAccent(_accentFor(v)),
    ),
    PhoneLinkSetting(
      id: 'theme.backgroundOpacity',
      label: 'Background picture strength',
      kind: PhoneLinkKind.number,
      min: 0,
      max: 1,
      step: 0.05,
      read: () => '${ThemeController.backgroundImageOpacity}',
      write: (v) => ThemeController.setBackgroundImageOpacity(double.parse(v)),
    ),
    PhoneLinkSetting(
      id: 'font.family',
      label: 'Font',
      kind: PhoneLinkKind.choice,
      choices: [for (final f in AppFontPrefs.fonts) f.family],
      read: () => AppFontPrefs.family,
      write: AppFontPrefs.setFamily,
    ),
    PhoneLinkSetting(
      id: 'playback.subtitleScale',
      label: 'Subtitle size',
      kind: PhoneLinkKind.number,
      min: 0.5,
      max: 2,
      step: 0.05,
      read: () => '${prefs.subtitleScale}',
      write: (v) => prefs.setSubtitleScale(double.parse(v)),
    ),
    PhoneLinkSetting(
      id: 'playback.quality',
      label: 'Stream quality',
      kind: PhoneLinkKind.choice,
      choices: const ['auto', 'highest', '1080p', '720p', '480p'],
      read: () => prefs.defaultQuality,
      write: prefs.setDefaultQuality,
    ),
    PhoneLinkSetting(
      id: 'playback.category',
      label: 'Prefer subtitles or dub',
      kind: PhoneLinkKind.choice,
      choices: const ['sub', 'dub'],
      read: () => prefs.defaultCategory,
      write: prefs.setDefaultCategory,
    ),
  ];
}

/// The preset [colour] names, or the default for a profile colour that is not
/// one of them — the list a phone is offered only holds presets.
String _accentName(Color colour) {
  final held = colour.toARGB32();
  for (final (name, preset) in ThemeController.accentPresets) {
    if (preset.toARGB32() == held) return name;
  }
  return ThemeController.accentPresets.first.$1;
}

Color _accentFor(String name) {
  for (final (label, colour) in ThemeController.accentPresets) {
    if (label == name) return colour;
  }
  return ThemeController.accentPresets.first.$2;
}
