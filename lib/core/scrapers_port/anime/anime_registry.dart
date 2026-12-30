import 'anime_sources.dart';

/// The anime servers confirmed to hand back a real stream, with the day they
/// were checked. Each answered for Frieren or Your Name episode 1 on that date.
///
/// The rest of the vendored set stays in `anime_sources.dart` as reference for
/// the day its endpoint is reverse engineered; nothing asks it meanwhile.
const verifiedAnimeServers = <String, String>{
  'MegaPlay': '2026-12-30',
  'MegaPlay Dub': '2026-12-30',
  'AnimeHeaven': '2026-12-30',
  'ANV': '2026-12-30',
  'ANV Dub': '2026-12-30',
  'ZokoAnime': '2026-12-30',
  'ZokoAnime Dub': '2026-12-30',
  'AnimeSalt': '2026-12-30',
  'AnimeWorld': '2026-12-30',
  'AnimeGG': '2026-12-30',
  'AnimeGG Dub': '2026-12-30',
  'ReCloud': '2026-12-30',
  'ReCloud Dub': '2026-12-30',
  'WatchHentai': '2026-12-30',
};

/// Every anime server that is known to work, in server order (MegaPlay first).
final List<AnimeServer> workingAnimeServers = [
  for (final s in animeServers)
    if (verifiedAnimeServers.containsKey(s.name)) s,
];
