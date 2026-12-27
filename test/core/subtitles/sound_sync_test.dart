import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:watch_app/core/subtitles/sound_sync.dart';

int _seed = 20260101;

/// Deterministic 0..[max) — a film's lines are not periodic, and a fixture
/// that repeats every 35 s would make every shift look equally good.
int _next(int max) {
  _seed = (_seed * 1103515245 + 12345) & 0x7fffffff;
  return _seed % max;
}

/// Dialogue from [from] to [to]: lines of 2 to 7 s with gaps of 1 to 8 s, with
/// a few long pauses, which is roughly what a drama's track looks like.
List<(double, double)> dialogue(double from, double to) {
  final out = <(double, double)>[];
  var t = from;
  while (t < to) {
    final len = 2.0 + _next(51) / 10;
    out.add((t, t + len));
    final pause = _next(10) == 0 ? 25.0 : 1.0 + _next(71) / 10;
    t += len + pause;
  }
  return out;
}

/// [Heard] stretches at [at] whose speech is exactly [cues] moved by [shift].
List<Heard> heardAt(
  List<(double, double)> cues,
  double shift, {
  List<double> at = const [600, 1200, 1800],
}) => [
  for (final start in at)
    Heard(start, () {
      final speech = Uint8List(4500);
      for (final (a, b) in cues) {
        for (
          var i = ((a + shift - start) * 100).ceil();
          i < ((b + shift - start) * 100).ceil();
          i++
        ) {
          // Detectors miss a tenth here and there; a perfect pattern would
          // score 1.0 at every shift and teach the test nothing.
          if (i >= 0 && i < speech.length && _next(20) != 0) speech[i] = 1;
        }
      }
      return speech;
    }()),
];

void main() {
  // Each test builds its own film; the generator's seed is global.
  setUp(() => _seed = 20260101);

  group('spokenLines', () {
    test('keeps dialogue and drops described sounds and songs', () {
      final lines = spokenLines([
        (0, 2, 'Where are you going?'),
        (2, 3, '[door shuts]'),
        (3, 4, '(laughs)'),
        (4, 6, '♪ la la ♪'),
        (6, 7, '   '),
        (7, 8, '<i>Yes.</i>'),
      ]);

      expect(lines, [(0.0, 2.0), (7.0, 8.0)]);
    });

    test('a cue with no duration is not speech', () {
      expect(spokenLines([(5, 5, 'Hi')]), isEmpty);
    });
  });

  group('listenAt', () {
    test('a film too short to stretch twice is not listened to', () {
      expect(listenAt([(0, 10)], 60, 0), isEmpty);
    });

    test('skips the opening and closing credits', () {
      final lines = [
        (0.0, 60.0), // title card
        (600.0, 2400.0), // the film
        (7000.0, 7100.0), // credits
      ];
      final places = listenAt(lines, 7200, 0);

      expect(places, isNotEmpty);
      expect(places.every((p) => p >= 180), isTrue);
      expect(places.every((p) => p <= 7200 - 360 - 45), isTrue);
    });

    test('lands where the dialogue is, not in silence', () {
      // Dialogue only from 20 minutes on; nothing in the first hour.
      final lines = [(1200.0, 2400.0)];
      final places = listenAt(lines, 7200, 0, count: 4);

      expect(places, hasLength(4));
      expect(places.where((p) => p >= 1200 && p <= 2400), isNotEmpty);
      expect(
        places.first,
        lessThanOrEqualTo(1200),
        reason: 'the first stretch is heard early, so lines are in time soon',
      );
    });
  });

  group('fitToSpeech', () {
    final cues = dialogue(400, 2300);

    test('finds a caption that is five seconds early', () {
      final fit = fitToSpeech(heardAt(cues, 5), cues);

      expect(fit.confident, isTrue, reason: fit.why);
      expect(fit.delayMs, closeTo(5000, 150));
      expect(fit.rate, 1);
    });

    test('finds a caption that is three seconds late', () {
      final fit = fitToSpeech(heardAt(cues, -3), cues);

      expect(fit.confident, isTrue, reason: fit.why);
      expect(fit.delayMs, closeTo(-3000, 150));
    });

    test('a caption that is already right is left where it is', () {
      final fit = fitToSpeech(heardAt(cues, 0), cues);

      expect(fit.confident, isTrue, reason: fit.why);
      expect(fit.delayMs.abs(), lessThan(120));
    });

    test('speech that has nothing to do with the lines is refused', () {
      // Speech everywhere, and nowhere: no shift can match the pattern.
      final flat = [
        for (var k = 0; k < 3; k++) Heard(200.0 + k * 600, Uint8List(4500)),
      ];

      final fit = fitToSpeech(flat, cues);

      expect(fit.confident, isFalse);
    });

    test('one stretch alone is not enough to judge by', () {
      final fit = fitToSpeech(heardAt(cues, 5, at: const [600]), cues);

      expect(fit.confident, isFalse);
      expect(fit.why, contains('too few'));
    });

    test('no lines at all is refused rather than guessed', () {
      final fit = fitToSpeech(heardAt(cues, 5), const []);

      expect(fit.confident, isFalse);
    });
  });
}
