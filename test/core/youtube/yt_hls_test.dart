import 'package:flutter_test/flutter_test.dart';
import 'package:watch_app/core/youtube/yt_hls.dart';

const _master = '''
#EXTM3U
#EXT-X-VERSION:6
#EXT-X-INDEPENDENT-SEGMENTS
#EXT-X-MEDIA:TYPE=AUDIO,GROUP-ID="audio",NAME="en",URI="hls_playlist/audio/en.m3u8"
#EXT-X-STREAM-INF:BANDWIDTH=1200000,RESOLUTION=640x360,CODECS="avc1.4d401e,mp4a.40.2"
hls_playlist/video/360p/index.m3u8
#EXT-X-STREAM-INF:BANDWIDTH=3000000,RESOLUTION=1280x720,CODECS="avc1.4d401f,mp4a.40.2"
hls_playlist/video/720p/index.m3u8
#EXT-X-STREAM-INF:BANDWIDTH=6000000,RESOLUTION=1920x1080,CODECS="avc1.640028,mp4a.40.2"
hls_playlist/video/1080p/index.m3u8
#EXT-X-STREAM-INF:BANDWIDTH=9000000,RESOLUTION=2560x1440,CODECS="avc1.640032,mp4a.40.2"
hls_playlist/video/1440p/index.m3u8
''';

void main() {
  final base = Uri.parse(
    'https://manifest.googlevideo.com/api/manifest/hls_playlist/expire/1/'
    'id/abc/itag/0/playlist/index.m3u8',
  );

  group('variants', () {
    test('reads every rendition with its height and resolves the URIs', () {
      final variants = YtHls.variants(_master, base);
      expect(variants.map((v) => v.height), [360, 720, 1080, 1440]);
      expect(
        variants.first.url,
        'https://manifest.googlevideo.com/api/manifest/hls_playlist/expire/1/'
        'id/abc/itag/0/playlist/hls_playlist/video/360p/index.m3u8',
      );
    });

    test('ignores the audio-only entries', () {
      final variants = YtHls.variants(_master, base);
      expect(variants, hasLength(4));
      expect(variants.any((v) => v.url.contains('audio')), isFalse);
    });

    test('a playlist with no renditions yields nothing', () {
      expect(YtHls.variants('#EXTM3U\n#EXT-X-ENDLIST\n', base), isEmpty);
    });
  });

  group('pick', () {
    test('takes the tallest rendition that fits the cap', () {
      final chosen = YtHls.pick(YtHls.variants(_master, base), maxHeight: 1080);
      expect(chosen?.height, 1080);
    });

    test('drops to 480 for the hero banner', () {
      final chosen = YtHls.pick(YtHls.variants(_master, base), maxHeight: 480);
      expect(chosen?.height, 360);
    });

    test('falls back to the lightest when nothing fits', () {
      final chosen = YtHls.pick(YtHls.variants(_master, base), maxHeight: 240);
      expect(chosen?.height, 360);
    });

    test('an empty playlist picks nothing', () {
      expect(YtHls.pick(const [], maxHeight: 1080), isNull);
    });
  });
}
