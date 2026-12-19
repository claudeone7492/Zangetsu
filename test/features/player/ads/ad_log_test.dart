import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:watch_app/core/logging/app_logger.dart';
import 'package:watch_app/features/player/ads/ad_log.dart';

void main() {
  late DebugPrintCallback original;

  setUp(() {
    original = debugPrint;
    AppLogger.instance.clearForTest();
    // What main() installs: every debugPrint also lands in the app log.
    debugPrint = (String? message, {int? wrapWidth}) {
      if (message != null) AppLogger.instance.log(message);
      original(message, wrapWidth: wrapWidth);
    };
  });

  tearDown(() {
    debugPrint = original;
    AppLogger.instance.clearForTest();
  });

  test('an ad line reaches the app log once, not twice', () async {
    AdLog.log('break due mid_1');
    await AppLogger.instance.flush();

    final hits = AppLogger.instance.contents
        .split('\n')
        .where((l) => l.contains('break due mid_1'))
        .toList();
    expect(hits, hasLength(1));
  });
}
