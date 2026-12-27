import 'sports_catalog.dart';
import 'xmltv_parser.dart';

/// Works out which guide entry is showing a fixture.
///
/// A fixture says "Arsenal vs Chelsea, 20:00"; a channel's guide says "Premier
/// League: Arsenal v Chelsea, 19:30–22:00". Neither names the other, so the
/// match is made on the teams: a programme is a candidate when it overlaps the
/// fixture's window, and the best candidate is the one that mentions the most
/// sides.
///
/// Ported from VyseTV's `match_finder.dart`, renamed because `MatchFinder` is
/// what the Flutter test framework calls its finders. Upstream also walks feeds portal
/// by portal to fetch guides on demand; that part is the caller's, because
/// this app already holds the parsed guide.
abstract final class FixtureFinder {
  /// How far before kick-off a guide entry may start and still be about the
  /// match — build-up shows start early. Likewise after it: penalties and
  /// analysis run long.
  static const before = Duration(minutes: 30);
  static const after = Duration(hours: 2, minutes: 30);

  /// Words too common in club names to tell two sides apart. "United" appears
  /// in half the league, so on its own it proves nothing.
  static const _generic = {
    'united',
    'city',
    'real',
    'club',
    'sporting',
    'athletic',
    'atletico',
    'inter',
    'state',
    'university',
    'town',
    'county',
    'rovers',
    'wanderers',
    'olympique',
    'racing',
    'deportivo',
    'sport',
    'sports',
    'team',
    'new',
    'saint',
  };

  /// Every channel in [guide] whose schedule looks like [fixture], best first.
  ///
  /// A guide is keyed by the guide's own channel id; the caller resolves those
  /// to playlist entries, which is the only part that needs a playlist.
  static List<({String channelId, EpgProgramme programme, int score})>
  channelsShowing({
    required SportsFixture fixture,
    required Map<String, List<EpgProgramme>> guide,
  }) {
    final hits = <({String channelId, EpgProgramme programme, int score})>[];
    for (final entry in guide.entries) {
      final found = _score(fixture, entry.value);
      final best = found.best;
      if (best == null || found.bestScore == 0) continue;
      hits.add((channelId: entry.key, programme: best, score: found.bestScore));
    }
    hits.sort((a, b) {
      final byScore = b.score.compareTo(a.score);
      if (byScore != 0) return byScore;
      return a.programme.start.compareTo(b.programme.start);
    });
    return hits;
  }

  /// The guide entry showing [fixture], or null when the guide has nothing
  /// that mentions either side inside the window.
  static EpgProgramme? bestEntry({
    required SportsFixture fixture,
    required List<EpgProgramme> guide,
  }) => _score(fixture, guide).best;

  /// How strongly a guide entry looks like the fixture, 0–2: one point per side
  /// named. Exposed because callers want to show the confidence they have.
  static int scoreOf({
    required SportsFixture fixture,
    required EpgProgramme programme,
  }) => _score(fixture, [programme]).bestScore;

  static ({EpgProgramme? best, int bestScore}) _score(
    SportsFixture fixture,
    List<EpgProgramme> guide,
  ) {
    final sides = sidesOf(fixture);
    if (sides.isEmpty || guide.isEmpty) return (best: null, bestScore: 0);

    final start = fixture.start;
    final from = start?.subtract(before);
    final to = start?.add(after);

    EpgProgramme? best;
    var bestScore = 0;
    for (final programme in guide) {
      // With no kick-off time there is no window to check against, so every
      // entry on the channel is a candidate.
      if (from != null && to != null) {
        final startsAfterWindow = !programme.start.isBefore(to);
        final endsBeforeWindow = !programme.stop.isAfter(from);
        if (startsAfterWindow || endsBeforeWindow) continue;
      }
      final text = ' ${fold('${programme.title} ${programme.description}')} ';
      final score = sides
          .where((side) => side.isNotEmpty && _mentions(text, side))
          .length;
      if (score > bestScore) {
        best = programme;
        bestScore = score;
      }
    }
    return (best: best, bestScore: bestScore);
  }

  /// The distinguishing words of each side of [fixture]. A title without a
  /// "vs" is treated as one side (a tournament or a single competitor).
  static List<List<String>> sidesOf(SportsFixture fixture) {
    final title = fixture.title;
    final parts = title.split(
      RegExp(r'\s+(?:vs?\.?|versus|v)\s+', caseSensitive: false),
    );
    if (parts.length >= 2) {
      return [tokens(parts.first), tokens(parts.sublist(1).join(' '))];
    }
    return [tokens(title), tokens(fixture.league.name)];
  }

  /// Lower case, accents folded to bare letters, punctuation to spaces. "Atlético"
  /// and "Atletico" have to be the same word.
  static String fold(String value) {
    const from = 'àáâãäåçèéêëìíîïñòóôõöùúûüýÿ';
    const to = 'aaaaaaceeeeiiiinooooouuuuyy';
    final out = StringBuffer();
    for (final rune in value.toLowerCase().runes) {
      final char = String.fromCharCode(rune);
      final index = from.indexOf(char);
      out.write(index < 0 ? char : to[index]);
    }
    return out.toString().replaceAll(RegExp(r'[^a-z0-9]+'), ' ');
  }

  /// Words worth matching on: four letters or more, and not a word every club
  /// has. Short words like "FC" or "SC" would match anything.
  static List<String> tokens(String value) => fold(
    value,
  ).split(' ').where((t) => t.length >= 4 && !_generic.contains(t)).toList();

  static bool _mentions(String text, List<String> tokens) => tokens.any(
    (t) => t.length >= 6 ? text.contains(t) : text.contains(' $t '),
  );
}
