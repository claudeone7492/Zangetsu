import 'package:flutter_test/flutter_test.dart';
import 'package:watch_app/core/playback/mpv_net_options.dart';

/// Guards the two regressions that made playback stall on a loop:
///
///  * `reconnect_streamed` / `reconnect_at_eof` turn the end of a read into a
///    reconnect, so a VOD re-dials (and waits `reconnect_delay_max`) again and
///    again — the "buffers every few seconds" report.
///  * the reconnect string was global, so an HLS source inherited the
///    file-host remedy it was never meant for.
void main() {
  group('streamLavfOptions', () {
    test('progressive files reconnect, but never treat EOF as a drop', () {
      final o = streamLavfOptions(hls: false);
      expect(o, contains('reconnect=1'));
      expect(o, contains('reconnect_on_network_error=1'));
      expect(o, isNot(contains('reconnect_streamed=1')));
      expect(o, isNot(contains('reconnect_at_eof=1')));
    });

    test('progressive reconnect is bounded, so failover can take over', () {
      final o = streamLavfOptions(hls: false);
      expect(o, contains('reconnect_delay_max=2'));
      expect(o, contains('reconnect_delay_total_max=10'));
    });

    test('HLS explicitly disables every reconnect switch', () {
      final o = streamLavfOptions(hls: true);
      expect(o, contains('reconnect=0'));
      expect(o, contains('reconnect_streamed=0'));
      expect(o, contains('reconnect_at_eof=0'));
      expect(o, contains('reconnect_on_network_error=0'));
      expect(o, isNot(contains('reconnect=1')));
    });
  });

  group('demuxerLavfOptions', () {
    test('HLS keeps the anti-leech reload fix and a short probe', () {
      expect(
        demuxerLavfOptions(hls: true),
        'extension_picky=0,allowed_extensions=ALL,http_persistent=0,'
        'analyzeduration=2000000',
      );
    });

    test('a progressive file keeps its connection alive', () {
      final o = demuxerLavfOptions(hls: false);
      expect(o, isNot(contains('http_persistent=0')));
      expect(o, contains('extension_picky=0,allowed_extensions=ALL'));
    });

    test('a local master re-allows https with comma-escaped whitelist', () {
      final o = demuxerLavfOptions(hls: true, localPlaylist: true);
      // mpv splits this option on commas, so the whitelist needs %len%.
      expect(o, endsWith(',protocol_whitelist=%35%'
          'file,crypto,data,http,https,tcp,tls'));
    });
  });
}
