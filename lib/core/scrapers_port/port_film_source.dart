import 'port_knaben.dart';
import 'scrapers.dart';

/// Where films and shows play from: one entry per vendored VyseTV scraper.
/// Vendored from VyseTV's `FilmSource`, minus its own Movy backend.
class FilmSource {
  const FilmSource({
    required this.id,
    required this.name,
    required this.note,
    this.scraper,
    this.filmsOnly = false,
    this.showsOnly = false,
    this.ready,
  });

  /// Stable key, kept in the saved order.
  final String id;
  final String name;

  /// One line about it for Settings.
  final String note;

  final Scraper? scraper;

  /// Only asked for films: it has nothing for episodes, or failed the checks with them.
  final bool filmsOnly;

  /// Only asked for episodes, the same way round.
  final bool showsOnly;

  /// Whether it can be asked at all. Null: always. FebBox: once the account
  /// token is on this device.
  final bool Function()? ready;

  bool get isReady => ready?.call() ?? true;
}

/// The sources confirmed to hand back a real, playable stream, with the day
/// they were checked. Every entry here answered for at least one of The Matrix,
/// Dune: Part Two or a Game of Thrones episode on that date.
///
/// A source that fails its check is taken out of [portedFilmSources] rather
/// than left in and switched off: asking a broken source costs every open a
/// timeout, and a list of dead switches is noise. Re-check and re-add the day
/// its endpoint is fixed.
const verifiedSources = <String, String>{
  'cinejoy': '2026-12-10',
  '111477': '2026-12-10',
  'vidlink': '2026-12-10',
  'meowtv': '2026-12-10',
  'vidzee': '2026-12-10',
  'yastream': '2026-12-10',
  'watchout': '2026-12-10',
  'streamrip': '2026-12-10',
  'vidrock': '2026-12-10',
  '4movies': '2026-12-10',
  'cinezo': '2026-12-10',
  'xpass': '2026-12-10',
};

/// Every ported source that is known to work, in VyseTV's default order.
///
/// The vendored scrapers that are not in [verifiedSources] stay in
/// `scrapers.dart` as reference for the day their endpoint is reverse
/// engineered, but nothing here reaches for them.
final List<FilmSource> portedFilmSources = [
  for (final s in portedSources)
    if (verifiedSources.containsKey(s.id)) s,
  // Not a scraper: an index, asked by title rather than by site. Last in the
  // list because its rows arrive as magnets, which resolve slower than a
  // direct link — the picker should offer the quick ones first.
  KnabenSource.entry,
];

/// The whole vendored set, verified or not — for the audit that decides
/// [verifiedSources], never for playback.
final List<FilmSource> allPortedFilmSources = portedSources;
