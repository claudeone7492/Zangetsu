/// The stream model the ported Usenet layer builds its results in.
///
/// VyseTV keeps these three classes in `lib/data/sources/addons.dart` (1939 lines)
/// next to its whole Stremio-addon stack. The Usenet layer only ever builds an
/// [AddonStream] out of one of its own releases and reads a handful of fields
/// back, so the classes are copied here with the addon machinery left out:
///
/// * `AddonStream.plugin` / `findHere` / the party key's plugin arm — a plugin
///   reference is `PluginRef` from the addon stack, and a watch party is not
///   ported (see AGENTS.md).
/// * `AddonStream.subtitles` — `SubtitleTrack` lives in the subtitles module.
/// * `AddonTarget.matchesStream` — it verifies a release against
///   `ParseTorrentTitle`, another addon-stack file; the Usenet ranking
///   (`usenet_ranking.dart`) does its own title/year work.
///
/// Everything else is verbatim, so a later addon port can swap this file's
/// classes for the real ones without touching the layer below it.
library;

import 'package:flutter/foundation.dart' show immutable;

/// What the built-in Usenet source's results say they came from. Upstream this
/// is the addon entry itself (`Addon.usenet`); the layer only carries it back
/// into `AddonStream.addon`.
@immutable
class Addon {
  const Addon({
    required this.manifestUrl,
    required this.id,
    required this.name,
    this.description = '',
    this.streams = false,
    this.streamTypes = const [],
  });

  /// Where its manifest is: `https://…/manifest.json`. The built-in source's is
  /// `builtin:usenet`.
  final String manifestUrl;
  final String id;
  final String name;
  final String description;
  final bool streams;
  final List<String> streamTypes;

  /// The app's own Usenet source: your Newznab indexers searched from this
  /// device, and what they find played straight from your Usenet providers
  /// through the engine. Off until it is set up in Settings > Usenet.
  static const usenet = Addon(
    manifestUrl: 'builtin:usenet',
    id: 'vyse.usenet',
    name: 'Usenet',
    description:
        'Built in. Searches your own Newznab indexers and plays what they find from your own Usenet providers, straight from this device. Set it up in Settings > Usenet.',
    streams: true,
    streamTypes: ['movie', 'series'],
  );
}

class AddonVideoRef {
  const AddonVideoRef({required this.season, required this.episode, required this.id, this.imdbSeason, this.imdbEpisode, this.inline = const []});
  final int season;
  final int episode;
  final String id;
  final int? imdbSeason;
  final int? imdbEpisode;

  /// The streams its addon put in the episode itself.
  final List<Map<String, dynamic>> inline;
}

/// What to ask addons for: one film, or one episode, under every id we know for it.
@immutable
class AddonTarget {
  const AddonTarget({
    required this.type,
    this.imdb,
    this.tmdb,
    this.kitsu,
    this.season,
    this.episode,
    this.anime = false,
    this.title,
    this.year,
    this.raw,
    this.video,
    this.imdbSeason,
    this.imdbEpisode,
    this.videos = const [],
    this.inline = const [],
    this.inlineFrom,
  });
  final String type; // movie, series (an addon title: whatever its addon calls it)
  final String? imdb;
  final int? tmdb;
  final int? kitsu;
  final int? season;
  final int? episode; // anime: counted straight through
  final bool anime;

  /// Its name and year, for the built-in source, which searches by title (Stremio addons go
  /// by the ids above). Not set for anime.
  final String? title;
  final int? year;

  /// A title from a metadata addon: its own id (`tt0944947`, `kitsu:7442`, `yt_id:…`), and for an
  /// episode the id its video goes by (`tt0944947:1:1`, `kitsu:7442:1`). An addon that takes
  /// these ids is asked for them as they are, the way Stremio asks.
  final String? raw;
  final String? video;

  /// Where IMDb counts the episode, for addons that only take IMDb's ids (null: unknown).
  final int? imdbSeason;
  final int? imdbEpisode;

  /// Every episode of that addon title, to find another episode's ids by.
  final List<AddonVideoRef> videos;

  /// Streams its details carry for this film or episode themselves (a video's `streams`), and
  /// the addon they came from: listed as that addon's own on the sources screen.
  final List<Map<String, dynamic>> inline;
  final Addon? inlineFrom;

  AddonTarget withEpisode(int? season, int? episode) {
    if (raw != null) {
      final v = videos.where((v) => v.season == season && v.episode == episode).firstOrNull;
      return AddonTarget(
        type: type,
        imdb: imdb,
        tmdb: tmdb,
        season: season,
        episode: episode,
        title: title,
        year: year,
        raw: raw,
        video: v?.id,
        imdbSeason: v?.imdbSeason,
        imdbEpisode: v?.imdbEpisode,
        videos: videos,
        inline: v?.inline ?? const [],
        inlineFrom: inlineFrom,
      );
    }
    return AddonTarget(type: type, imdb: imdb, tmdb: tmdb, kitsu: kitsu, season: season, episode: episode, anime: anime, title: title, year: year);
  }

  /// The id [prefixes] understands (an addon that names none takes IMDb ids), or null.
  String? idFor(List<String> prefixes) {
    bool takes(String id) => prefixes.isEmpty ? id.startsWith('tt') : prefixes.any(id.startsWith);
    if (raw != null) {
      final episodeOf = video != null || (season != null && episode != null);
      final own = video ?? (episodeOf ? '$raw:$season:$episode' : raw!);
      if (takes(own)) return own;
      // IMDb's and TMDB's ids, for an episode only where IMDb's numbers for it are known
      final s = imdbSeason, e = imdbEpisode;
      final known = !episodeOf || type == 'movie' || (s != null && e != null);
      for (final id in [
        if (imdb != null && known) episodeOf && type != 'movie' ? '$imdb:$s:$e' : imdb!,
        if (tmdb != null && known) episodeOf && type != 'movie' ? 'tmdb:$tmdb:$s:$e' : 'tmdb:$tmdb',
      ]) {
        if (takes(id)) return id;
      }
      return null;
    }
    final series = isSeriesType;
    final tt = imdb == null ? null : (anime ? (series ? null : imdb) : (series ? '$imdb:$season:$episode' : imdb));
    final kt = kitsu == null ? null : (series ? 'kitsu:$kitsu:$episode' : 'kitsu:$kitsu');
    final tm = tmdb == null || anime ? null : (series ? 'tmdb:$tmdb:$season:$episode' : 'tmdb:$tmdb');
    for (final id in anime ? [kt, tt] : [tt, tm]) {
      if (id == null) continue;
      if (prefixes.isEmpty ? id.startsWith('tt') : prefixes.any(id.startsWith)) return id;
    }
    return null;
  }

  /// Whether this target represents an episodic catalog/series type (including Short Dramas).
  bool get isSeriesType => type == 'series' || type == 'shorts' || type == 'short';

  /// Whether [streamTypes] applies to a given [mediaType] (`shorts` never matches plain `series`).
  static bool typeMatches(String mediaType, {required bool anime, required List<String> streamTypes}) {
    if (streamTypes.isEmpty) return true;
    final t = mediaType.toLowerCase();
    if (t == 'shorts' || t == 'short') {
      return streamTypes.contains('shorts') || streamTypes.contains('short');
    }
    return streamTypes.contains(t) || (anime && streamTypes.contains('anime'));
  }

  bool typeOk(List<String> types) => typeMatches(type, anime: anime, streamTypes: types);
}

/// One stream an addon offered: for the Usenet layer, one release its indexers
/// found, with the NZB the engine opens.
class AddonStream {
  AddonStream({
    required this.addon,
    required this.url,
    required this.text,
    this.name = '',
    this.description = '',
    this.filename,
    this.bingeGroup,
    this.headers = const {},
    this.sizeBytes,
    this.infoHash,
    this.fileIdx,
    this.trackers = const [],
    this.external,
    this.qualities = const [],
    this.hls,
    this.nzbUrl,
    this.usenetServers = const [],
    this.fileMustInclude,
    this.usenetRelease,
    this.thumbsVtt,
  });
  final Addon addon;
  final String? thumbsVtt;

  /// A release on Usenet: its NZB, which the Usenet engine opens (lib/core/vendored/usenet). From
  /// an addon (Stremio's `nzbUrl`) or from your own indexers (the built-in Usenet source).
  final String? nzbUrl;
  bool get usenet => nzbUrl != null;

  /// The Usenet servers an addon names for its NZB (Stremio's `servers`, `nntps://user:pass@host`
  /// addresses); empty: your own providers (Settings > Usenet).
  final List<String> usenetServers;

  /// Which file of the release to play, by a pattern the addon gives (Stremio's
  /// `fileMustInclude`); [fileIdx] names it by its place instead.
  final String? fileMustInclude;

  /// What your indexers said of a release the built-in Usenet source found: the indexer, the
  /// release's name, size, age, and how it went before.
  final Object? usenetRelease;

  /// An HLS playlist, said by its source (a plugin's link need not end in .m3u8); null: by its link.
  final bool? hls;
  final String url; // empty for a torrent, and for a plugin's link still to be found on this device
  final String? external;
  final List<({String label, String url})> qualities;
  final String? infoHash;
  final int? fileIdx;
  final List<String> trackers;
  bool get torrent => infoHash != null;
  final String text; // the addon's name + description lines, as sent
  final String name; // its name line(s), e.g. Torrentio over 4k
  final String description; // the rest, as the addon formatted it
  final String? filename;
  final String? bingeGroup; // the same release for the next episode
  final Map<String, String> headers;
  final int? sizeBytes;

  /// It plays in the player (a link or a torrent), rather than opening elsewhere.
  bool get playable => external == null;

  /// The release's file name: the hint, or the first line of the description that looks like one.
  late final String? release = filename ??
      text.split('\n').skip(1).map((l) => l.trim()).where((l) => RegExp(r'\S+[.\s]\S+').hasMatch(l) && l.length > 12 && !l.contains('👤')).firstOrNull;
}
