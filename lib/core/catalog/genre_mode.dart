// How a genre narrows a list: not at all, any of (OR: a title has at least
// one of the genres so marked), must have (AND: every one of them) or not
// (NOT: none of them). A genre chip moves on through them in that order with
// each tap (OK on a remote), and back to off.
//
// Ported from VyseTV 1.1.8 (`data/catalog/genre_mode.dart`), logic intact.

/// The four states a genre chip cycles through.
enum GenreMode {
  off,
  or,
  and,
  not;

  GenreMode get next => GenreMode.values[(index + 1) % GenreMode.values.length];
}

/// Genres picked three ways, as Discover keeps them: [or] any of, [and] all
/// of, [not] none of. A genre is in one of the three at most.
typedef GenreSets = ({Set<String> or, Set<String> and, Set<String> not});

const GenreSets emptyGenreSets = (or: <String>{}, and: <String>{}, not: <String>{});

GenreMode genreModeIn(GenreSets s, String name) => s.or.contains(name)
    ? GenreMode.or
    : (s.and.contains(name)
          ? GenreMode.and
          : (s.not.contains(name) ? GenreMode.not : GenreMode.off));

/// [s] with [name] moved to [mode] (and out of the other two sets).
GenreSets withGenreMode(GenreSets s, String name, GenreMode mode) {
  final or = {...s.or}..remove(name);
  final and = {...s.and}..remove(name);
  final not = {...s.not}..remove(name);
  switch (mode) {
    case GenreMode.or:
      or.add(name);
    case GenreMode.and:
      and.add(name);
    case GenreMode.not:
      not.add(name);
    case GenreMode.off:
      break;
  }
  return (or: or, and: and, not: not);
}

/// One tap on [name]'s chip: off -> or -> and -> not -> off.
GenreSets cycleGenre(GenreSets s, String name) =>
    withGenreMode(s, name, genreModeIn(s, name).next);

final _notWordOrDigit = RegExp(r'[^a-z0-9]+');

/// Two spellings of one genre: case, spacing and punctuation are ignored, so
/// "Sci-Fi", "SciFi" and "sci fi" all meet.
String _genreKey(String s) => s.toLowerCase().replaceAll(_notWordOrDigit, '');

bool _same(String a, String b) => _genreKey(a) == _genreKey(b);

/// Whether a title whose genres are [has] passes: one of [or] (when there are
/// any), every one of [and] and none of [not]. Case-insensitive, since two
/// sources spell "Sci-Fi" and "SciFi" differently.
bool genresMatch(
  Iterable<String> has, {
  Set<String> or = const {},
  Set<String> and = const {},
  Set<String> not = const {},
}) {
  bool contains(String genre) => has.any((h) => _same(h, genre));
  return (or.isEmpty || or.any(contains)) &&
      and.every(contains) &&
      !not.any(contains);
}

/// [items] with only those passing [or]/[and]/[not].
List<T> filterByGenres<T>(
  List<T> items,
  Iterable<String> Function(T) genresOf, {
  Set<String> or = const {},
  Set<String> and = const {},
  Set<String> not = const {},
}) => or.isEmpty && and.isEmpty && not.isEmpty
    ? items
    : [
        for (final i in items)
          if (genresMatch(genresOf(i), or: or, and: and, not: not)) i,
      ];
