import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:watch_app/core/catalog/random_episode.dart';
import 'package:watch_app/core/models/episode.dart';

Episode _ep(
  int n, {
  String? date,
  int? season,
  String? unavailable,
}) => Episode(
  id: 'e$n',
  title: 'Episode $n',
  url: 'https://example.test/$n',
  number: n.toDouble(),
  date: date,
  season: season,
  unavailable: unavailable,
);

void main() {
  final now = DateTime(2026, 6, 15);

  group('isAired', () {
    test('an episode dated today or earlier has aired', () {
      expect(isAired(_ep(1, date: '2026-06-15'), now: now), isTrue);
      expect(isAired(_ep(1, date: '2020-01-01'), now: now), isTrue);
    });

    test('an episode dated after today has not', () {
      expect(isAired(_ep(1, date: '2026-06-16'), now: now), isFalse);
      expect(isAired(_ep(1, date: '2026-06-16 20:00'), now: now), isFalse);
    });

    test('a date with a time still compares on the day', () {
      expect(isAired(_ep(1, date: '2026-06-15 23:30'), now: now), isTrue);
    });

    test('an episode with no date is taken as aired', () {
      expect(isAired(_ep(1), now: now), isTrue);
    });

    test('an episode flagged unavailable never has', () {
      expect(isAired(_ep(1, date: '2020-01-01', unavailable: 'audio'), now: now), isFalse);
    });
  });

  group('randomEpisode', () {
    test('null when nothing has aired', () {
      final eps = [
        _ep(1, date: '2027-01-01'),
        _ep(2, date: '2027-02-01'),
      ];
      expect(randomEpisode(eps, now: now, random: math.Random(1)), isNull);
    });

    test('never returns an episode that has not aired', () {
      final eps = [
        _ep(1, date: '2020-01-01', season: 1),
        _ep(2, date: '2027-01-01', season: 2),
        _ep(3, date: '2020-02-01', season: 2),
      ];
      for (var seed = 0; seed < 50; seed++) {
        final pick = randomEpisode(eps, now: now, random: math.Random(seed));
        expect(pick, isNotNull);
        expect(isAired(pick!.$1, now: now), isTrue);
      }
    });

    test('every aired episode is reachable, across seasons', () {
      final eps = [
        _ep(1, date: '2020-01-01', season: 1),
        _ep(2, date: '2020-02-01', season: 3),
        _ep(3, date: '2020-03-01', season: 3),
        _ep(4, date: '2030-01-01', season: 4),
      ];
      final seen = <String>{};
      for (var seed = 0; seed < 200; seed++) {
        final pick = randomEpisode(eps, now: now, random: math.Random(seed));
        seen.add(pick!.$1.id);
      }
      expect(seen, {'e1', 'e2', 'e3'});
    });

    test('the season of the pick travels with it', () {
      final eps = [_ep(5, date: '2020-01-01', season: 4)];
      final pick = randomEpisode(eps, now: now, random: math.Random(3));
      expect(pick!.$2, 4);
    });

    test('a caller can supply its own notion of aired', () {
      final eps = [_ep(1), _ep(2)];
      final pick = randomEpisode(
        eps,
        aired: (e) => e.id == 'e2',
        random: math.Random(0),
      );
      expect(pick!.$1.id, 'e2');
    });
  });
}
