import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../../../core/logging/app_logger.dart';

/// Writes the ad layer's decisions to a file on external storage, so a device
/// in someone else's hands can report back without adb.
///
/// Lands at `<external files dir>/zangetsu-ads.log`, which is
/// `/sdcard/Android/data/<package>/files/zangetsu-ads.log` on a phone. The
/// folder needs no permission on any supported Android version.
class AdLog {
  AdLog._();

  static const String fileName = 'zangetsu-ads.log';
  static const int _maxBytes = 512 * 1024;

  static File? _file;
  static Future<void> _chain = Future<void>.value();

  /// Null until the first line is written and the directory is resolved.
  static String? get path => _file?.path;

  static void log(String message) {
    debugPrint('[ads] $message');
    // Also into the app's own log, which Settings → Logs can copy or share —
    // the only route to a file the user can actually reach on Android 11+.
    AppLogger.instance.log('ads | $message');
    final stamp = DateTime.now().toIso8601String().substring(11, 23);
    final line = '$stamp $message\n';
    _chain = _chain.then((_) => _append(line)).catchError((Object _) {});
  }

  static Future<void> _append(String line) async {
    try {
      final file = _file ?? await _resolve();
      if (file == null) return;
      if (await file.exists() && await file.length() > _maxBytes) {
        await file.rename('${file.path}.old');
      }
      await file.writeAsString(line, mode: FileMode.append, flush: false);
    } catch (_) {
      // Logging must never take the player down with it.
    }
  }

  static Future<File?> _resolve() async {
    try {
      final dir = await getExternalStorageDirectory() ??
          await getApplicationDocumentsDirectory();
      final file = File('${dir.path}/$fileName');
      if (!await file.exists()) {
        await file.create(recursive: true);
        await file.writeAsString(
          'zangetsu ad layer log — ${DateTime.now().toIso8601String()}\n',
        );
      }
      _file = file;
      return file;
    } catch (_) {
      return null;
    }
  }
}
