import 'package:hive/hive.dart';

/// The MovieBox account token, if the user pasted one.
///
/// MovieBox answers an anonymous visitor with a 23-second teaser for every
/// title (`freeNum: 0`), so real streams key off a signed-in session's token.
/// Read at request time from the box the ported-source settings already open,
/// so nothing has to be loaded at boot and a widget test with no Hive gets an
/// empty string rather than a throw.
class MovieBoxToken {
  MovieBoxToken._();

  static const boxName = 'ported_source_prefs';
  static const key = 'movieboxToken';

  static String get value {
    try {
      if (!Hive.isBoxOpen(boxName)) return '';
      return '${Hive.box(boxName).get(key) ?? ''}'.trim();
    } catch (_) {
      return '';
    }
  }

  static Future<void> set(String token) async {
    if (!Hive.isBoxOpen(boxName)) return;
    await Hive.box(boxName).put(key, token.trim());
  }
}
