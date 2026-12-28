import 'package:flutter_test/flutter_test.dart';
import 'package:watch_app/core/playback/decode_check.dart';

QualityAsk q(
  String url, {
  String codecs = 'video/hevc',
  int width = 3840,
  int height = 2160,
  double frameRate = 24,
}) => (
  url: url,
  codecs: codecs,
  width: width,
  height: height,
  frameRate: frameRate,
);

void main() {
  tearDown(() => DecodeCheck.debugAnswers = null);

  test('a 1080p quality is never asked about', () async {
    final asked = <List<QualityAsk>>[];
    DecodeCheck.debugAnswers = (list) {
      asked.add(list);
      return List.filled(list.length, 'yes');
    };
    final all = [q('a', width: 1920, height: 1080), q('b')];
    await DecodeCheck.playable(all);
    expect(asked.single.map((x) => x.url), ['b']);
  });

  test('a quality with no codec or size is not asked about', () async {
    var calls = 0;
    DecodeCheck.debugAnswers = (list) {
      calls++;
      return List.filled(list.length, 'yes');
    };
    final all = [q('no-codec', codecs: ''), q('no-size', width: 0, height: 0)];
    expect((await DecodeCheck.playable(all)).length, 2);
    expect(calls, 0);
  });

  test(
    'a quality the device says no to is left out, the rest kept in order',
    () async {
      DecodeCheck.debugAnswers = (list) => [
        for (final x in list) x.url == 'h264-4k' ? 'no' : 'yes',
      ];
      final all = [
        q('hevc-4k'),
        q('h264-4k', codecs: 'video/avc'),
        q('1080p', width: 1920, height: 1080),
      ];
      final kept = await DecodeCheck.playable(all);
      expect(kept.map((x) => x.url), ['hevc-4k', '1080p']);
    },
  );

  test('when every quality would go, the list stays as it was', () async {
    DecodeCheck.debugAnswers = (list) => List.filled(list.length, 'no');
    final all = [q('a'), q('b')];
    expect((await DecodeCheck.playable(all)).map((x) => x.url), ['a', 'b']);
  });

  test('a short answer is treated as no answer', () async {
    DecodeCheck.debugAnswers = (list) => const [];
    final all = [q('a'), q('b')];
    expect((await DecodeCheck.playable(all)).length, 2);
  });

  test('the mime asked about has its parameters cut off', () async {
    final asked = <QualityAsk>[];
    DecodeCheck.debugAnswers = (list) {
      asked.addAll(list);
      return List.filled(list.length, 'yes');
    };
    await DecodeCheck.playable([q('a', codecs: 'video/hevc;profile=main')]);
    expect(asked.single.codecs, 'video/hevc;profile=main');
  });

  test('a hardware AV1 answer is remembered, including "no"', () async {
    DecodeCheck.debugHardwareAv1 = false;
    expect(await DecodeCheck.hardwareAv1(), isFalse);
    expect(DecodeCheck.cachedHardwareAv1, isFalse);
    DecodeCheck.debugHardwareAv1 = null;
  });
}
