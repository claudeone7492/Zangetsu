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
      expect(o, contains('reconnect_max_retries=20'));
      expect(o, contains('reconnect_delay_total_max=30'));
    });

    test('keeps the retry backoff the older builds need', () {
      // FFmpeg 7 dropped `reconnect_delay`, but a build without it retries a
      // host that answers 200 and resets the body at once in a hot loop (80k
      // attempts in a minute in the local drop test). The HLS string carries
      // no reconnect at all, so neither does it carry a delay.
      expect(streamLavfOptions(hls: false), contains('reconnect_delay=1'));
      expect(streamLavfOptions(hls: true), isNot(contains('reconnect_delay=')));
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
    test('strict transport adds the per-request connection fix', () {
      expect(
        demuxerLavfOptions(strictTransport: true),
        'extension_picky=0,allowed_extensions=ALL,http_persistent=0,'
        'analyzeduration=2000000',
      );
    });

    test('every other source keeps connection reuse', () {
      // A fresh TCP+TLS per segment is only a remedy for anti-leech CDNs; on a
      // normal HLS host it just adds a handshake to every segment.
      final o = demuxerLavfOptions();
      expect(o, isNot(contains('http_persistent=0')));
      expect(o, contains('extension_picky=0,allowed_extensions=ALL'));
      expect(o, contains('analyzeduration=2000000'));
    });

    test('a local master re-allows https with comma-escaped whitelist', () {
      final o = demuxerLavfOptions(localPlaylist: true);
      // mpv splits this option on commas, so the whitelist needs %len%.
      expect(
        o,
        endsWith(
          ',protocol_whitelist=%35%'
          'file,crypto,data,http,https,tcp,tls',
        ),
      );
    });
  });
}
