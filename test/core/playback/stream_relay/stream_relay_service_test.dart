import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:watch_app/core/playback/stream_relay/stream_relay_service.dart';

void main() {
  test('only DASH manifests are relayed', () {
    expect(StreamRelay.isDashUrl('https://x/master.mpd'), isTrue);
    expect(
      StreamRelay.isDashUrl('https://x/manifest.mpd?token=1'),
      isTrue,
    );
    expect(StreamRelay.isDashUrl('https://x/master.m3u8'), isFalse);
    expect(StreamRelay.isDashUrl('https://x/file.mp4'), isFalse);
  });

  test('an ordinary URL is handed back untouched (null = keep it)', () async {
    expect(
      await StreamRelay.wrapIfNeeded('https://x/master.m3u8'),
      isNull,
    );
    expect(await StreamRelay.wrapIfNeeded('/local/file.mp4'), isNull);
  });

  test(
    'a real DASH manifest comes back as a loopback HLS playlist',
    () async {
      final wrapped = await StreamRelay.wrapIfNeeded(
        'https://dash.akamaized.net/akamai/bbb_30fps/bbb_30fps.mpd',
      );
      if (wrapped == null) {
        markTestSkipped('relay could not reach the network');
        return;
      }
      expect(wrapped, startsWith('http://127.0.0.1:'));
      expect(wrapped, contains('.m3u8'));

      // The playlist the player would open: real HLS, rewritten to loopback
      // addresses so every piece is fetched by the relay.
      final client = HttpClient();
      final res = await (await client.getUrl(Uri.parse(wrapped))).close();
      final body = await res.transform(utf8.decoder).join();
      client.close(force: true);
      expect(res.statusCode, 200);
      expect(body, startsWith('#EXTM3U'));
      expect(
        body.contains('#EXT-X-TARGETDURATION') ||
            body.contains('#EXT-X-STREAM-INF'),
        isTrue,
        reason: 'expected a media or master playlist',
      );
      expect(body, contains('127.0.0.1'));
    },
    timeout: const Timeout(Duration(minutes: 2)),
  );
}
