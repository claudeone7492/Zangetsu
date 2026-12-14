import 'package:flutter_test/flutter_test.dart';
import 'package:watch_app/core/models/episode.dart';
import 'package:watch_app/core/models/episode_title.dart';

void main() {
  group('carryEpisodeDisplayMeta', () {
    // Detail paints catalogue/AniZip titles, then the matched source's
    // "Episode N" list lands. Display must stay on the metadata stack.
    test('keeps AniZip names when the source only has Episode N', () {
      final previous = [
        const Episode(
          id: '1',
          title: 'Episode 1',
          number: 1,
          url: 'zm://a/ep/1',
          metaTitle: 'Homecoming',
          description: 'Naruto returns.',
        ),
      ];
      final next = [
        const Episode(
          id: '1',
          title: 'Episode 1',
          number: 1,
          url: 'zm://a/ep/1',
        ),
      ];
      final out = carryEpisodeDisplayMeta(previous, next);
      expect(out.single.metaTitle, 'Homecoming');
      expect(out.single.description, 'Naruto returns.');
    });

    // Better Call Saul shape: six seasons, each restarting at episode 1. The
    // catalogue rows carry seasons and real names; the source's season-1 rows
    // are numbered 1..10 with generic titles.
    Episode cat(int season, int n) => Episode(
      id: 'cat-$season-$n',
      title: 'S$season E$n',
      number: n.toDouble(),
      url: 'cat://$season/$n',
      season: season,
      metaTitle: 'S$season E$n name',
      thumbnail: 'thumb-$season-$n',
    );

    test('carries the matching season, never the last one with that number',
        () {
      final previous = [
        for (var s = 1; s <= 6; s++)
          for (var n = 1; n <= 10; n++) cat(s, n),
      ];
      final next = [
        for (var n = 1; n <= 10; n++)
          Episode(
            id: 'src-$n',
            title: 'Episode $n',
            number: n.toDouble(),
            url: 'src://$n',
            season: 1,
          ),
      ];

      final out = carryEpisodeDisplayMeta(previous, next);

      expect(out.map((e) => e.metaTitle), [
        for (var n = 1; n <= 10; n++) 'S1 E$n name',
      ]);
      expect(out.map((e) => e.thumbnail), [
        for (var n = 1; n <= 10; n++) 'thumb-1-$n',
      ]);
      expect(out.every((e) => e.season == 1), isTrue);
      expect(out.map((e) => e.url), [for (var n = 1; n <= 10; n++) 'src://$n']);
    });

    test('does not borrow a season when the number is ambiguous', () {
      final previous = [cat(1, 1), cat(5, 1)];
      final next = [
        const Episode(
          id: 'src-1',
          title: 'Episode 1',
          number: 1,
          url: 'src://1',
        ),
      ];

      final out = carryEpisodeDisplayMeta(previous, next);

      expect(out.single.season, isNull);
      expect(out.single.metaTitle, isNull);
      expect(out.single.thumbnail, isNull);
    });

    test('still carries the season when the number is unique', () {
      final previous = [cat(2, 3)];
      final next = [
        const Episode(
          id: 'src-3',
          title: 'Episode 3',
          number: 3,
          url: 'src://3',
        ),
      ];

      final out = carryEpisodeDisplayMeta(previous, next);

      expect(out.single.season, 2);
      expect(out.single.metaTitle, 'S2 E3 name');
    });

    test('does not overwrite a real source title with a generic catalogue one',
        () {
      final previous = [
        const Episode(
          id: '1',
          title: 'Episode 1',
          number: 1,
          url: 'zm://a/ep/1',
        ),
      ];
      final next = [
        const Episode(
          id: '1',
          title: 'The Bridge to Peace',
          number: 1,
          url: 'zm://a/ep/1',
        ),
      ];
      final out = carryEpisodeDisplayMeta(previous, next);
      expect(out.single.title, 'The Bridge to Peace');
    });
  });

  group('indexOfUniqueEpisodeNumber', () {
    Episode ep(int season, int n) => Episode(
      id: 'S${season}E$n',
      title: 'Episode $n',
      number: n.toDouble(),
      url: 'src://$season/$n',
      season: season,
    );

    test('finds the only episode with that number', () {
      final eps = [ep(2, 3), ep(2, 4), ep(2, 5)];
      expect(indexOfUniqueEpisodeNumber(eps, 4), 1);
    });

    test('refuses to pick between seasons that restart numbering', () {
      final eps = [
        for (var s = 1; s <= 6; s++)
          for (var n = 1; n <= 10; n++) ep(s, n),
      ];
      expect(indexOfUniqueEpisodeNumber(eps, 1), -1);
      expect(indexOfUniqueEpisodeNumber(eps, 2), -1);
    });

    test('no number and no match both give -1', () {
      final eps = [ep(1, 1), ep(1, 2)];
      expect(indexOfUniqueEpisodeNumber(eps, null), -1);
      expect(indexOfUniqueEpisodeNumber(eps, 9), -1);
    });
  });
}
