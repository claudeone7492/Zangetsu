import 'package:flutter_test/flutter_test.dart';
import 'package:watch_app/core/playback/playback_failure.dart';

void main() {
  group('why it did not play', () {
    test('a dead link is named as one', () {
      expect(
        PlaybackFailure.words('Loading failed: HTTP error 404').why,
        'the server no longer has this file',
      );
      expect(
        PlaybackFailure.words('', cause: 'server-http-404').why,
        'the server no longer has this file',
      );
    });

    test('a refusal keeps its status, so a 403 is not read as a 404', () {
      expect(
        PlaybackFailure.words('response code: 403').why,
        'the server refused it (403)',
      );
      expect(PlaybackFailure.words('HTTP error 429').why, contains('busy'));
      expect(
        PlaybackFailure.words('HTTP error 503').why,
        'the server is not answering (503)',
      );
    });

    test('a missing picture decoder names the codec it wanted', () {
      final why = PlaybackFailure.words(
        'Video track present but no decoder available: video/dolby-vision',
      ).why;
      expect(why, contains('no Dolby Vision decoder'));
      expect(why, contains('HDR10'));
    });

    test('a missing sound decoder names its codec too', () {
      final why = PlaybackFailure.words(
        'Audio track present but no decoder available: audio/eac3-joc',
      ).why;
      expect(why, contains('no decoder for this sound'));
      expect(why, contains('Dolby Atmos'));
    });

    test('a decoder that took the video and showed nothing says so', () {
      expect(
        PlaybackFailure.words('decoder hang').why,
        "this device's decoder took the video and showed nothing",
      );
    });

    test(
      'a link that never answered is distinguished from one that stopped',
      () {
        expect(
          PlaybackFailure.words('Connection timed out').why,
          'the link did not answer',
        );
        expect(
          PlaybackFailure.words('stalled while buffering').why,
          'the link stopped sending',
        );
      },
    );

    test(
      'an engine sentence nobody has met is shown, shortened and scrubbed',
      () {
        final why = PlaybackFailure.words(
          'weird failure at https://cdn.example.test/secret-path/token.m3u8 '
          'while opening',
        ).why;
        expect(why, contains('cdn.example.test'));
        expect(why, isNot(contains('secret-path')));
        expect(why, isNot(contains('https://')));
      },
    );

    test('a placeholder message leaves nothing to say', () {
      expect(PlaybackFailure.words('Playback error').why, isEmpty);
      expect(PlaybackFailure.words('Unknown error').why, isEmpty);
    });
  });

  group('the three parts', () {
    test('a title says whether it ever started', () {
      expect(PlaybackFailure.words('x').title, "This link didn't play");
      expect(
        PlaybackFailure.words('x', started: true).title,
        'Playback stopped',
      );
    });

    test('a decoder failure points at the fallback player when it is off', () {
      final w = PlaybackFailure.words('decoder init failed', handOverOff: true);
      expect(w.hint, contains('Settings'));
      expect(w.hint, contains('pick another source'));
    });

    test(
      'a decoder failure with the fallback on only suggests another source',
      () {
        final w = PlaybackFailure.words('decoder init failed');
        expect(w.hint, 'Pick another source');
      },
    );

    test('with nothing else to pick there is no advice to pick it', () {
      final w = PlaybackFailure.words(
        'video/avc: no decoder available',
        otherSources: false,
      );
      expect(w.hint, isEmpty);
    });

    test('the one-line form reads as a sentence', () {
      final line = PlaybackFailure.line(
        PlaybackFailure.words('HTTP error 404'),
      );
      expect(
        line,
        "This link didn't play: the server no longer has this file. "
        'Pick another source',
      );
    });
  });

  group('scrubbing', () {
    test('an address becomes its host', () {
      expect(
        PlaybackFailure.scrub(
          'failed: https://files.example.com/a/b?token=abc, retrying',
        ),
        contains('files.example.com, retrying'),
      );
    });

    test('a file path with no host becomes a placeholder', () {
      expect(
        PlaybackFailure.scrub('cannot open file:///storage/emulated/0/a.mkv'),
        'cannot open (address)',
      );
    });

    test('text with no addresses is left alone', () {
      expect(
        PlaybackFailure.scrub('no decoder available'),
        'no decoder available',
      );
    });
  });
}
