import 'package:flutter_test/flutter_test.dart';
import 'package:watch_app/core/youtube/innertube_player.dart';

/// A trimmed `/player` response: one client answering with adaptive-only
/// formats (what the app clients actually return), a progressive file on one
/// quality, a ciphered format that must be dropped, and an audio track.
Map<String, dynamic> _response() => {
  'playabilityStatus': {'status': 'OK'},
  'videoDetails': {
    'videoId': 'Way9Dexny3w',
    'title': 'Dune: Part Two | Official Trailer',
    'author': 'Warner Bros. Pictures',
  },
  'streamingData': {
    'formats': [
      {
        'itag': 18,
        'url': 'https://rr1---sn-x.googlevideo.com/muxed18',
        'mimeType': 'video/mp4; codecs="avc1.42001E, mp4a.40.2"',
        'height': 360,
        'bitrate': 500000,
      },
    ],
    'adaptiveFormats': [
      {
        'itag': 137,
        'url': 'https://rr1---sn-x.googlevideo.com/v137',
        'mimeType': 'video/mp4; codecs="avc1.640028"',
        'height': 1080,
        'bitrate': 3008412,
      },
      {
        'itag': 399,
        'url': 'https://rr1---sn-x.googlevideo.com/v399',
        'mimeType': 'video/mp4; codecs="av01.0.08M.08"',
        'height': 1080,
        'bitrate': 1441967,
      },
      {
        'itag': 136,
        'url': 'https://rr1---sn-x.googlevideo.com/v136',
        'mimeType': 'video/mp4; codecs="avc1.4D401F"',
        'height': 720,
        'bitrate': 819103,
      },
      {
        'itag': 134,
        'url': 'https://rr1---sn-x.googlevideo.com/v134',
        'mimeType': 'video/mp4; codecs="avc1.4D401E"',
        'height': 360,
        'bitrate': 400000,
      },
      {
        'itag': 140,
        'url': 'https://rr1---sn-x.googlevideo.com/a140',
        'mimeType': 'audio/mp4; codecs="mp4a.40.2"',
        'bitrate': 128000,
      },
      {
        'itag': 251,
        'url': 'https://rr1---sn-x.googlevideo.com/a251',
        'mimeType': 'audio/webm; codecs="opus"',
        'bitrate': 160000,
      },
    ],
  },
};

void main() {
  group('YouTubeMedia.parse', () {
    test('reads adaptive, muxed and audio out of one response', () {
      final media = YouTubeMedia.parse(_response(), client: 'VISIONOS');
      expect(media, isNotNull);
      expect(media!.client, 'VISIONOS');
      expect(media.title, 'Dune: Part Two | Official Trailer');
      expect(media.video, hasLength(4));
      expect(media.audio, hasLength(2));
      expect(media.muxed, hasLength(1));
      expect(media.isEmpty, isFalse);
    });

    test('drops ciphered formats instead of handing back unusable URLs', () {
      final response = _response();
      final adaptive = (response['streamingData'] as Map)['adaptiveFormats']
          as List;
      // Replace the only 1080p H.264 entry with a cipher: nothing playable at
      // that quality must remain.
      adaptive[0] = {
        'itag': 137,
        'signatureCipher':
            's=XYZ&sp=sig&url=https%3A%2F%2Frr1---sn-x.googlevideo.com%2Fv137',
        'mimeType': 'video/mp4; codecs="avc1.640028"',
        'height': 1080,
      };
      final media = YouTubeMedia.parse(response, client: 'IOS')!;
      expect(
        media.video.where((f) => f.itag == 137),
        isEmpty,
        reason: 'a ciphered format has no URL to play',
      );
    });

    test('a walled or errored response yields no media', () {
      expect(
        YouTubeMedia.parse({
          'playabilityStatus': {
            'status': 'LOGIN_REQUIRED',
            'reason': 'Sign in to confirm you’re not a bot',
          },
        }, client: 'IOS'),
        isNull,
      );
      expect(
        YouTubeMedia.parse({
          'playabilityStatus': {'status': 'OK'},
          'streamingData': {'adaptiveFormats': <Object>[]},
        }, client: 'IOS'),
        isNull,
      );
    });

    test('tells a dead video apart from a refused one', () {
      expect(
        YouTubeMedia.isGoneResponse({
          'playabilityStatus': {
            'status': 'ERROR',
            'reason': 'Video unavailable',
          },
        }),
        isTrue,
      );
      expect(
        YouTubeMedia.isGoneResponse({
          'playabilityStatus': {
            'status': 'LOGIN_REQUIRED',
            'reason': 'Sign in to confirm you’re not a bot',
          },
        }),
        isFalse,
      );
    });
  });

  group('track selection', () {
    final media = YouTubeMedia.parse(_response(), client: 'VISIONOS')!;

    test('HD takes the tallest H.264 track, never AV1 at the same height', () {
      final video = media.bestVideo(hd: true)!;
      expect(video.itag, 137);
      expect(video.height, 1080);
    });

    test('the light pick stays at or below 480p', () {
      final video = media.bestVideo(hd: false)!;
      expect(video.itag, 134);
      expect(video.height, 360);
    });

    test('audio prefers m4a over a higher-bitrate opus track', () {
      expect(media.bestAudio()!.itag, 140);
    });

    test('muxed is what a download gets', () {
      expect(media.bestMuxed!.itag, 18);
    });
  });

  group('HLS', () {
    test('a response that carries a playlist is playable even with no format URLs', () {
      final media = YouTubeMedia.parse({
        'playabilityStatus': {'status': 'OK'},
        'videoDetails': {'videoId': 'Way9Dexny3w'},
        'streamingData': {
          'hlsManifestUrl': 'https://manifest.googlevideo.com/api/manifest/hls_playlist/x.m3u8',
          'adaptiveFormats': [
            {'itag': 137, 'url': 'https://rr1---sn-x.googlevideo.com/v137', 'mimeType': 'video/mp4; codecs="avc1.640028"', 'height': 1080},
          ],
        },
      }, client: 'VISIONOS');
      expect(media, isNotNull);
      expect(media!.hlsUrl, startsWith('https://manifest.googlevideo.com'));
      expect(media.isEmpty, isFalse);
    });

    test('a response with no playlist leaves the field null', () {
      final media = YouTubeMedia.parse(_response(), client: 'VISIONOS');
      expect(media?.hlsUrl, isNull);
    });

    test('the user agent of a ladder client is recoverable by name', () {
      expect(InnertubePlayer.userAgentFor('VISIONOS'), contains('AppleWebKit'));
      expect(InnertubePlayer.userAgentFor('nope'), isNull);
    });
  });

  group('client ladder', () {
    test('leads with the client that serves direct URLs', () {
      expect(streamClients.first.name, 'VISIONOS');
    });

    test('has no duplicate client identities', () {
      final names = streamClients.map((c) => c.name).toList();
      expect(names.toSet(), hasLength(names.length));
    });

    test('a client context carries the device fields YouTube binds URLs to', () {
      final client = streamClients.first;
      final context = client.context;
      expect(context['clientName'], 'VISIONOS');
      expect(context['osName'], 'visionOS');
      expect(context['deviceMake'], 'Apple');
      expect(client.number, '101');
    });
  });
}
