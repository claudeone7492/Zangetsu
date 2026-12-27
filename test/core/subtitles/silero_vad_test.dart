import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:watch_app/core/subtitles/silero_vad.dart';

/// 16 kHz mono: [seconds] of a waveform built from [hzs], at [amplitude].
Float32List tone(List<double> hzs, double seconds, {double amplitude = .3}) {
  final n = (seconds * 16000).round();
  final out = Float32List(n);
  for (var i = 0; i < n; i++) {
    var v = 0.0;
    for (final hz in hzs) {
      v += math.sin(2 * math.pi * hz * i / 16000);
    }
    out[i] = amplitude * v / hzs.length;
  }
  return out;
}

void main() {
  late SileroVad model;

  setUpAll(() {
    final file = File('assets/models/silero/ggml-silero-v6.2.0.bin');
    model = SileroVad.parse(file.readAsBytesSync());
  });

  test('the bundled weights parse to a 512-sample window', () {
    expect(model.window, 512);
  });

  test('silence is not speech', () {
    final pcm = Float32List(16000 * 3);
    final speech = model.detectSpeech(
      Int16List.fromList([for (final v in pcm) (v * 32768).round()]),
    );

    final spoken = speech.fold<int>(0, (a, b) => a + b);
    expect(speech.length, 300, reason: '3 s at 100 a second');
    expect(spoken, lessThan(30), reason: 'at most a tenth of it');
  });

  test('chances stay inside 0..1 and are one per window', () {
    final probs = model.probabilities(tone([440], 1));

    expect(probs.length, (16000 + model.window - 1) ~/ model.window);
    for (final p in probs) {
      expect(p, inInclusiveRange(0, 1));
    }
  });

  test('a voice-like pattern scores higher than silence', () {
    // A 150 Hz fundamental with two harmonics is a crude vowel; enough for the
    // detector to prefer it to nothing at all.
    final voice = tone([150, 300, 450, 600], 2);
    final quiet = Float32List(16000 * 2);

    double mean(Float32List pcm) {
      final p = model.probabilities(pcm);
      return p.fold<double>(0, (a, b) => a + b) / p.length;
    }

    expect(mean(voice), greaterThan(mean(quiet)));
  });
}
