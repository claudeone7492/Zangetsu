import 'dart:ui' show Size;

import 'package:flutter_test/flutter_test.dart';
import 'package:watch_app/core/playback/audio_channel_limit.dart';
import 'package:watch_app/core/playback/picture_shape.dart';

void main() {
  group('PictureShape', () {
    test('only the shapes about the screen are kept across sessions', () {
      expect(PictureShape.fit.kept, isTrue);
      expect(PictureShape.fill.kept, isTrue);
      expect(PictureShape.stretch.kept, isTrue);
      expect(PictureShape.wide.kept, isFalse);
      expect(PictureShape.square.kept, isFalse);
      expect(PictureShape.cinema.kept, isFalse);
    });

    test('a forced shape left over from another video reads as Fit', () {
      expect(PictureShape.fromId('21:9'), PictureShape.fit);
      expect(PictureShape.fromId('fill'), PictureShape.fill);
      expect(PictureShape.fromId(null), PictureShape.fit);
      expect(PictureShape.fromId('nonsense'), PictureShape.fit);
    });

    test('only Fill crops, and only the forced shapes and Stretch reshape', () {
      expect(PictureShape.fill.panscan, '1.0');
      for (final s in PictureShape.values.where((s) => s != PictureShape.fill)) {
        expect(s.panscan, '0');
      }
      expect(PictureShape.wide.aspectOverride(const Size(1600, 900)), '16:9');
      expect(PictureShape.square.aspectOverride(null), '4:3');
      expect(PictureShape.cinema.aspectOverride(null), '21:9');
      expect(PictureShape.fit.aspectOverride(const Size(1600, 900)), 'no');
      expect(PictureShape.fill.aspectOverride(null), 'no');
    });

    test('Stretch pulls the picture to the box, and leaves it alone without one', () {
      expect(
        PictureShape.stretch.aspectOverride(const Size(400, 200)),
        '2.0000',
      );
      expect(PictureShape.stretch.aspectOverride(null), 'no');
      expect(PictureShape.stretch.aspectOverride(const Size(4, 0)), 'no');
    });

    test('the button cycles Fit, Fill, Stretch, and a forced shape goes back', () {
      expect(PictureShape.fit.next, PictureShape.fill);
      expect(PictureShape.fill.next, PictureShape.stretch);
      expect(PictureShape.stretch.next, PictureShape.fit);
      expect(PictureShape.cinema.next, PictureShape.fit);
    });
  });

  group('AudioChannelLimit', () {
    test('each limit is the mpv value mpv actually takes', () {
      expect(AudioChannelLimit.original.mpvChannels, 'auto-safe');
      expect(AudioChannelLimit.surround51.mpvChannels, 'stereo,5.1');
      expect(AudioChannelLimit.stereo.mpvChannels, 'stereo');
    });

    test('only a stereo fold mixes the centre away, so only it is boosted', () {
      expect(AudioChannelLimit.stereo.foldsCenter, isTrue);
      expect(AudioChannelLimit.surround51.foldsCenter, isFalse);
      expect(AudioChannelLimit.surround51.centerMixLevel(6), isNull);
      expect(AudioChannelLimit.original.centerMixLevel(6), isNull);
    });

    test('the centre coefficient is Kodi\u2019s 10^((-3 + boost)/20)', () {
      expect(AudioChannelLimit.stereo.centerMixLevel(0), 'center_mix_level=0.7079');
      expect(AudioChannelLimit.stereo.centerMixLevel(6), 'center_mix_level=1.4125');
      // Beyond 12 dB is not a downmix any more, and is clamped.
      expect(
        AudioChannelLimit.stereo.centerMixLevel(30),
        AudioChannelLimit.stereo.centerMixLevel(12),
      );
    });

    test('an unknown saved value reads as the source layout', () {
      expect(AudioChannelLimit.fromId('7.1'), AudioChannelLimit.original);
      expect(AudioChannelLimit.fromId(null), AudioChannelLimit.original);
      expect(AudioChannelLimit.fromId('stereo'), AudioChannelLimit.stereo);
    });
  });
}
