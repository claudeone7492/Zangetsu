import 'package:flutter_test/flutter_test.dart';
import 'package:watch_app/core/catalog/genre_mode.dart';

void main() {
  group('chip cycling', () {
    test('a tap moves off -> or -> and -> not -> off', () {
      var s = emptyGenreSets;
      expect(genreModeIn(s, 'Drama'), GenreMode.off);

      s = cycleGenre(s, 'Drama');
      expect(genreModeIn(s, 'Drama'), GenreMode.or);

      s = cycleGenre(s, 'Drama');
      expect(genreModeIn(s, 'Drama'), GenreMode.and);

      s = cycleGenre(s, 'Drama');
      expect(genreModeIn(s, 'Drama'), GenreMode.not);

      s = cycleGenre(s, 'Drama');
      expect(genreModeIn(s, 'Drama'), GenreMode.off);
      expect(s.or, isEmpty);
      expect(s.and, isEmpty);
      expect(s.not, isEmpty);
    });

    test('a genre lives in one set at most', () {
      var s = withGenreMode(emptyGenreSets, 'Comedy', GenreMode.or);
      s = withGenreMode(s, 'Comedy', GenreMode.not);
      expect(s.or, isEmpty);
      expect(s.and, isEmpty);
      expect(s.not, {'Comedy'});
    });
  });

  group('genresMatch', () {
    test('or: at least one of them', () {
      expect(genresMatch(['Drama', 'Comedy'], or: {'Comedy', 'Horror'}), isTrue);
      expect(genresMatch(['Drama'], or: {'Comedy', 'Horror'}), isFalse);
    });

    test('and: every one of them', () {
      expect(genresMatch(['Drama', 'Comedy'], and: {'Drama', 'Comedy'}), isTrue);
      expect(genresMatch(['Drama'], and: {'Drama', 'Comedy'}), isFalse);
    });

    test('not: none of them', () {
      expect(genresMatch(['Drama'], not: {'Horror'}), isTrue);
      expect(genresMatch(['Drama', 'Horror'], not: {'Horror'}), isFalse);
    });

    test('the three combine', () {
      const or = {'Action', 'Comedy'};
      const and = {'Action'};
      const not = {'Horror'};
      expect(genresMatch(['Action'], or: or, and: and, not: not), isTrue);
      expect(genresMatch(['Comedy'], or: or, and: and, not: not), isFalse);
      expect(
        genresMatch(['Action', 'Horror'], or: or, and: and, not: not),
        isFalse,
      );
    });

    test('an empty filter passes everything', () {
      expect(genresMatch(const []), isTrue);
      expect(genresMatch(['Anything']), isTrue);
    });

    test('spelling differences do not defeat a match', () {
      expect(genresMatch(['SciFi'], or: {'Sci-Fi'}), isTrue);
      expect(genresMatch([' sci-fi '], and: {'Sci-Fi'}), isTrue);
    });
  });

  test('filterByGenres keeps the order and drops the rest', () {
    final items = [
      (title: 'A', genres: ['Drama']),
      (title: 'B', genres: ['Comedy']),
      (title: 'C', genres: ['Drama', 'Comedy']),
    ];
    final kept = filterByGenres(
      items,
      (i) => i.genres,
      and: {'Drama', 'Comedy'},
    );
    expect(kept.map((i) => i.title), ['C']);
  });
}
