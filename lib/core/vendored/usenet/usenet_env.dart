/// The device questions the ported Usenet code asks.
///
/// Upstream imports `core/platform/platform_detector.dart` (`PlatformDetector.isTV`)
/// and `core/platform/tizen_tv.dart` (`TizenTv.isTv`, `TizenTv.library`). Zangetsu
/// ships Android phone/TV only, so:
///
/// * [isTv] reads the app's own process-wide [AppMode] (registered in GetIt at
///   boot); unregistered — tests, headless — is a phone.
/// * [tizenLibrary] is always null (upstream returns the file name its Tizen build
///   installed): there is no Tizen build here.
library;

import 'package:get_it/get_it.dart';

import '../../app_mode.dart';

class UsenetEnv {
  const UsenetEnv._();

  static bool get isTv {
    final i = GetIt.instance;
    return i.isRegistered<AppMode>() ? i<AppMode>().isTv : false;
  }

  /// The Tizen build's engine library (upstream `TizenTv.library(name)`).
  static String? tizenLibrary(String name) => null;
}
