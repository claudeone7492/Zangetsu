import 'package:flutter_test/flutter_test.dart';
import 'package:watch_app/core/playback/mpv_tuning.dart';

/// The trailer player used to open its stream with mpv's stock values — 1s of
/// read-ahead, a 3s hold per underrun — which is why a clip that arrives at
/// roughly realtime froze for seconds at a time. These pin the values both
/// players now share.
void main() {
  Map<String, String> tuning({
    int bufferSecs = 60,
    String maxBytes = '128MiB',
    String maxBackBytes = '48MiB',
  }) => streamingTuning(
    bufferSecs: bufferSecs,
    maxBytes: maxBytes,
    maxBackBytes: maxBackBytes,
  );

  group('streamingTuning', () {
    test('reads far ahead instead of mpv\'s one second', () {
      final t = tuning();
      expect(t['cache'], 'yes');
      expect(t['cache-secs'], '60');
      expect(t['demuxer-readahead-secs'], '60');
      expect(t['demuxer-max-bytes'], '128MiB');
      expect(t['demuxer-max-back-bytes'], '48MiB');
    });

    test('holds an underrun for 2s, not mpv\'s 3', () {
      final t = tuning();
      expect(t['cache-pause'], 'yes');
      expect(t['cache-pause-wait'], '2');
    });

    test('bounds a silent connection well under mpv\'s 60s default', () {
      expect(tuning()['network-timeout'], '20');
    });

    test('follows the cache preset instead of hardcoding one', () {
      final low = tuning(
        bufferSecs: 15,
        maxBytes: '32MiB',
        maxBackBytes: '16MiB',
      );
      expect(low['cache-secs'], '15');
      expect(low['demuxer-max-bytes'], '32MiB');
      final high = tuning(
        bufferSecs: 120,
        maxBytes: '512MiB',
        maxBackBytes: '128MiB',
      );
      expect(high['demuxer-readahead-secs'], '120');
      expect(high['demuxer-max-bytes'], '512MiB');
    });
  });
}
