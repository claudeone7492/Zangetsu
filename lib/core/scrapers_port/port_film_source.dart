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

/// Every ported source, in VyseTV's default order.
final List<FilmSource> portedFilmSources = portedSources;
