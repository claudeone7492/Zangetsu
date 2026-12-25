import 'dart:async';

import 'package:dio/dio.dart';
import 'package:youtube_explode_dart/youtube_explode_dart.dart';

import '../app_config.dart';
import '../models/provider_info.dart';
import '../youtube/innertube_gateway.dart';
import '../youtube/innertube_player.dart';
import '../youtube/youtube_gateway.dart';

/// A trailer's playable URLs.
///
/// YouTube's app clients no longer hand out muxed (video+audio in one file)
/// streams, so a trailer is normally a video-only track plus an audio-only one
/// that the player attaches as an external track. [muxed] is filled only when
/// the response happened to include a progressive file, which is what a
/// download wants.
class TrailerStream {
  const TrailerStream({
    required this.video,
    this.audio,
    this.muxed,
    this.height,
    this.client,
    this.userAgent,
    this.hls = false,
  });

  final String video;
  final String? audio;
  final String? muxed;
  final int? height;
  final String? client;

  /// [video] is an HLS variant playlist rather than a file. The picture and the
  /// sound are inside it, so the player opens it alone.
  final bool hls;

  /// The identity the URLs were issued to. googlevideo answers 403 to a
  /// request that does not present it, so a player has to send it along.
  final String? userAgent;

  /// What the player should send for these URLs to be accepted.
  Map<String, String> get httpHeaders => {
    if (userAgent != null && userAgent!.isNotEmpty) 'User-Agent': userAgent!,
    'Referer': 'https://www.youtube.com/',
  };

  bool get hasSeparateAudio => audio != null && audio!.isNotEmpty;
}

/// Resolves a YouTube trailer id for a title, then resolves that id to playable
/// URLs.
///
/// Streaming sources (AllAnime / NetMirror) don't expose trailers, so the title
/// is matched against a free/keyed metadata API:
///   • Anime  → AniList GraphQL (free, no key).
///   • Movie/TV → TMDB (key-gated; disabled when `kTmdbApiKey` is empty).
///
/// Neither is required any more. When they have nothing — no TMDB key in the
/// build, a title TMDB has no trailer for, an AniList entry with no trailer —
/// the title is searched on YouTube and the best trailer-shaped result is used.
/// That fallback is what stops "most titles have no trailer" being true: the
/// metadata APIs only ever covered a slice of the catalogue, and the slice they
/// missed is why the hero sat on a static cover.
class TrailerService {
  TrailerService(
    this._dio, {
    InnertubePlayer? player,
    YoutubeGateway? search,
  }) : _player = player ?? InnertubePlayer(),
       _search = search ?? InnertubeGateway();

  final Dio _dio;
  final InnertubePlayer _player;
  final YoutubeGateway _search;

  static const String _anilistEndpoint = 'https://graphql.anilist.co';
  // TMDB v3 — api_key attached by the Dio interceptor (initDependencies).
  static const String _tmdbBase = 'https://api.themoviedb.org/3';

  static const String _anilistQuery =
      'query(\$search:String){ Media(search:\$search, type:ANIME){ '
      'id title{romaji english} trailer{ id site } } }';

  /// Returns a YouTube video id for the title, or null. Cheap + best-effort.
  ///
  /// Metadata first (it is the title's own trailer, not a search guess), then
  /// YouTube search.
  Future<String?> youtubeId({
    required String title,
    String? englishTitle,
    required ProviderType type,
    String? year,
  }) async {
    final fromMetadata = await metadataTrailerId(
      title: title,
      englishTitle: englishTitle,
      type: type,
      year: year,
    );
    if (fromMetadata != null && fromMetadata.isNotEmpty) return fromMetadata;
    return searchTrailerId(title: title, englishTitle: englishTitle, year: year);
  }

  /// The trailer id the metadata APIs know, or null.
  Future<String?> metadataTrailerId({
    required String title,
    String? englishTitle,
    required ProviderType type,
    String? year,
  }) async {
    switch (type) {
      case ProviderType.anime:
        return _anilistTrailer(title: title, englishTitle: englishTitle);
      case ProviderType.movie:
        return _tmdbTrailer(
          title: title,
          englishTitle: englishTitle,
          year: year,
        );
      case ProviderType.manga:
      case ProviderType.novel:
        // No trailer source for reading types.
        return null;
    }
  }

  /// The trailer id YouTube search finds for the title, or null when nothing
  /// scored like a trailer.
  Future<String?> searchTrailerId({
    required String title,
    String? englishTitle,
    String? year,
  }) async {
    final name = (englishTitle != null && englishTitle.trim().isNotEmpty)
        ? englishTitle.trim()
        : title.trim();
    if (name.isEmpty) return null;
    // "official trailer" is what the studios put in the title; asking for it
    // is what keeps reviews and clips out of the top of the result list.
    final query = [
      name,
      if (year != null && year.trim().isNotEmpty) year.trim(),
      'official trailer',
    ].join(' ');
    try {
      final results = await _search.search(query);
      return pickTrailer(results, title: name, year: year);
    } catch (_) {
      return null;
    }
  }

  /// Picks the most trailer-shaped result from a search page, or null.
  ///
  /// Pure and public so the scoring can be tested against real result shapes
  /// without a network call. The rule that matters most is the duration window:
  /// a "trailer" that runs 90 minutes is the film, and one that runs 40 seconds
  /// is a clip — both play badly in the hero.
  static String? pickTrailer(
    List<YoutubeVideoInfo> results, {
    required String title,
    String? year,
  }) {
    if (results.isEmpty) return null;
    final wanted = _tokens(title);
    if (wanted.isEmpty) return results.first.id;

    String? bestId;
    var bestScore = 0.0;
    for (final video in results) {
      // A result that shares no word with the title is a different film, and
      // one that shares less than half of it is a different film with a
      // familiar word in the name. Neither may autoplay.
      final score = _score(video, wanted: wanted, year: year);
      if (score <= 0) continue;
      if (score > bestScore) {
        bestScore = score;
        bestId = video.id;
      }
    }
    // Below this, the "best" result is a guess about a different title. Better
    // to leave the cover static than autoplay the wrong film's trailer.
    return bestScore >= _minScore ? bestId : null;
  }

  static const double _minScore = 30;

  static double _score(
    YoutubeVideoInfo video, {
    required Set<String> wanted,
    String? year,
  }) {
    final haystack = _tokens('${video.title} ${video.author}');
    final titleTokens = _tokens(video.title);
    final authorTokens = _tokens(video.author);
    final matched = wanted.where(titleTokens.contains).length;
    if (matched == 0) return 0;
    if (matched / wanted.length < 0.5) return 0;
    var score = (matched / wanted.length) * 55;

    final lower = video.title.toLowerCase();
    if (lower.contains('trailer')) score += 25;
    if (lower.contains('official')) score += 8;
    if (lower.contains('teaser')) score += 4;

    // Words that mean this is about the film rather than the film's trailer.
    const wrongShape = [
      'review',
      'reaction',
      'recap',
      'explained',
      'ending',
      'behind the scenes',
      'interview',
      'commentary',
      'full movie',
      'full film',
      'gameplay',
      'fan made',
      'fan trailer',
      'concept',
      'parody',
      'spoiler',
      'breakdown',
      'how it',
    ];
    for (final word in wrongShape) {
      if (lower.contains(word)) score -= 45;
    }

    // A regional dub of the same trailer plays fine but is the wrong audio for
    // this app, so it only wins when nothing else matched.
    const dubbed = [
      'hindi',
      'dub',
      'tamil',
      'telugu',
      'malayalam',
      'español',
      'latino',
      'subtitulado',
      'vostfr',
      'deutsch',
      'français',
    ];
    for (final word in dubbed) {
      if (lower.contains(word)) score -= 12;
    }

    // A channel named after a studio is more likely the rights holder than a
    // re-uploader.
    const studios = [
      'pictures',
      'studios',
      'studio',
      'official',
      'netflix',
      'hbo',
      'warner',
      'universal',
      'paramount',
      'sony',
      'disney',
      'marvel',
      'lionsgate',
      'a24',
      'crunchyroll',
      'aniplex',
      'toei',
      'mappa',
      'ufotable',
      'prime video',
      'apple tv',
      'amazon',
    ];
    if (studios.any(haystack.contains)) score += 8;

    // The channel naming itself in the video — "Marvel Entertainment" uploading
    // "Marvel Studios' …" — is the closest thing to proof that the rights
    // holder posted it, which is what separates it from a re-upload of the same
    // cut with the same words in the title.
    if (authorTokens.any(titleTokens.contains)) score += 10;

    // A trailing "(2019)" is a re-upload convention; studio uploads date their
    // videos in the description instead.
    if (RegExp(r'\(\d{4}\)\s*$').hasMatch(video.title)) score -= 8;

    if (year != null && year.isNotEmpty) {
      if (lower.contains(year)) score += 6;
      final published = video.published?.year.toString();
      if (published == year) score += 4;
    }

    final seconds = video.duration?.inSeconds ?? 0;
    if (seconds == 0) {
      // Unknown length is neither rewarded nor punished, but it must not
      // outrank a result that is known to be the right shape.
      score -= 5;
    } else if (seconds >= 30 && seconds <= 300) {
      score += 12;
    } else if (seconds < 15 || seconds > 480) {
      score -= 30;
    }

    return score;
  }

  static final RegExp _split = RegExp(r'[^a-z0-9]+');

  static const Set<String> _stopWords = {
    'the',
    'a',
    'an',
    'and',
    'of',
    'in',
    'on',
    'to',
    'part',
    'vol',
  };

  static Set<String> _tokens(String text) => text
      .toLowerCase()
      .split(_split)
      .where((t) => t.length > 1 && !_stopWords.contains(t))
      .toSet();

  // ── Playable URLs ─────────────────────────────────────────────────────────

  /// Resolves [youtubeId] to the URLs a player can open.
  ///
  /// [hd] caps the video track at 1080p; without it the lightest sensible track
  /// is chosen, which is what the cover-fitted hero wants. Returns null when
  /// every client refused.
  ///
  /// Two extraction paths are started together, because they fail in different
  /// places. The innertube ladder gives the best picture, but its URLs are only
  /// handed on once they have proved they serve bytes (see
  /// `InnertubePlayer.serves`); `youtube_explode_dart` asks the old watch-page
  /// client for a progressive file, which the ladder's clients never offer.
  /// Racing them means one wait instead of two when the ladder is walled.
  Future<TrailerStream?> stream(String youtubeId, {bool hd = false}) async {
    if (youtubeId.isEmpty) return null;
    final progressive = _progressiveStream(youtubeId);
    unawaited(progressive);

    final media = await _player.resolve(youtubeId);
    if (media != null) {
      final userAgent = InnertubePlayer.userAgentFor(media.client);
      final maxHeight = hd ? 1080 : 480;
      final hls = media.hlsUrl;
      if (hls != null) {
        final variant = await _player.narrowHls(
          hls,
          maxHeight: maxHeight,
          userAgent: userAgent,
        );
        if (variant != null) {
          return TrailerStream(
            video: variant,
            height: maxHeight,
            client: '${media.client}-hls',
            userAgent: userAgent,
            hls: true,
          );
        }
      }
      final video = media.bestVideo(hd: hd);
      if (video != null) {
        return TrailerStream(
          video: video.url,
          audio: media.bestAudio()?.url,
          muxed: media.bestMuxed?.url,
          height: video.height,
          client: media.client,
          userAgent: userAgent,
        );
      }
    }
    return progressive;
  }

  /// The `youtube_explode_dart` path: a muxed 360p file when YouTube still
  /// serves one to the watch-page client, else its adaptive pair. Both are
  /// probed, so a walled 403 comes back as null rather than as a URL that
  /// strands the player.
  Future<TrailerStream?> _progressiveStream(String youtubeId) async {
    final yt = YoutubeExplode();
    try {
      final manifest = await yt.videos.streamsClient.getManifest(
        youtubeId,
        requireWatchPage: false,
      );
      final muxed = manifest.muxed.isEmpty
          ? null
          : manifest.muxed.withHighestBitrate();
      if (muxed != null && await _player.serves(muxed.url.toString())) {
        return TrailerStream(
          video: muxed.url.toString(),
          muxed: muxed.url.toString(),
          height: muxed.videoResolution.height,
          client: 'progressive',
        );
      }
      if (manifest.videoOnly.isEmpty) return null;
      final video = manifest.videoOnly.withHighestBitrate();
      if (!await _player.serves(video.url.toString())) return null;
      final audio = manifest.audioOnly.isEmpty
          ? null
          : manifest.audioOnly.withHighestBitrate();
      return TrailerStream(
        video: video.url.toString(),
        audio: audio?.url.toString(),
        height: video.videoResolution.height,
        client: 'progressive-adaptive',
      );
    } catch (_) {
      return null;
    } finally {
      yt.close();
    }
  }

  /// True when YouTube says the video itself is gone — the id is stale, and a
  /// search hit is worth trying instead.
  bool isGone(String youtubeId) => _player.isGone(youtubeId);

  /// A progressive (video+audio) file for saving offline, or null.
  ///
  /// Separate from [stream] because saving needs one file and the ladder's
  /// clients rarely serve one. Returns only URLs that proved they serve bytes,
  /// so a save never starts on a file YouTube will refuse halfway.
  Future<String?> muxedUrl(String youtubeId) async {
    if (youtubeId.isEmpty) return null;
    final media = await _player.resolve(youtubeId);
    final muxed = media?.bestMuxed;
    if (media != null &&
        muxed != null &&
        await _player.serves(
          muxed.url,
          userAgent: InnertubePlayer.userAgentFor(media.client),
        )) {
      return muxed.url;
    }
    return (await _progressiveStream(youtubeId))?.muxed;
  }

  // ── Anime: AniList GraphQL ────────────────────────────────────────────────

  Future<String?> _anilistTrailer({
    required String title,
    String? englishTitle,
  }) async {
    final search = (englishTitle != null && englishTitle.isNotEmpty)
        ? englishTitle
        : title;
    try {
      final res = await _dio.post<dynamic>(
        _anilistEndpoint,
        data: {
          'query': _anilistQuery,
          'variables': {'search': search},
        },
        options: Options(
          headers: {
            'Content-Type': 'application/json',
            'Accept': 'application/json',
          },
        ),
      );
      final data = _asMap(res.data);
      final media = _asMap(_asMap(data?['data'])?['Media']);
      final trailer = _asMap(media?['trailer']);
      if (trailer == null) return null;
      final site = trailer['site']?.toString().toLowerCase();
      final id = trailer['id']?.toString();
      if (site == 'youtube' && id != null && id.isNotEmpty) return id;
      return null;
    } catch (_) {
      return null;
    }
  }

  // ── Movie/TV: TMDB ────────────────────────────────────────────────────────

  Future<String?> _tmdbTrailer({
    required String title,
    String? englishTitle,
    String? year,
  }) async {
    // Builds shipped without a TMDB key would only ever get a 401 here, once
    // per detail page. Skip the round trip and go straight to search.
    if (kTmdbApiKey.trim().isEmpty) return null;
    final query = (englishTitle != null && englishTitle.isNotEmpty)
        ? englishTitle
        : title;
    try {
      final search = await _dio.get<dynamic>(
        '$_tmdbBase/search/multi',
        queryParameters: {'query': query},
      );
      final results = _asList(_asMap(search.data)?['results']);
      if (results == null || results.isEmpty) return null;

      // Keep only movie/tv results, then prefer one whose release year matches.
      final candidates = results
          .map(_asMap)
          .whereType<Map<String, dynamic>>()
          .where((r) {
            final mt = r['media_type']?.toString();
            return mt == 'movie' || mt == 'tv';
          })
          .toList();
      if (candidates.isEmpty) return null;

      Map<String, dynamic> picked = candidates.first;
      if (year != null && year.isNotEmpty) {
        for (final r in candidates) {
          if (_tmdbYear(r) == year) {
            picked = r;
            break;
          }
        }
      }

      final mediaType = picked['media_type']?.toString();
      final id = picked['id']?.toString();
      if (id == null || id.isEmpty || mediaType == null) return null;

      final videos = await _dio.get<dynamic>(
        '$_tmdbBase/$mediaType/$id/videos',
      );
      final vids = _asList(_asMap(videos.data)?['results'])
          ?.map(_asMap)
          .whereType<Map<String, dynamic>>()
          .where((v) => v['site']?.toString() == 'YouTube')
          .toList();
      if (vids == null || vids.isEmpty) return null;

      // Prefer Trailer, then Teaser, then any YouTube video.
      Map<String, dynamic>? best;
      for (final v in vids) {
        if (v['type']?.toString() == 'Trailer') {
          best = v;
          break;
        }
      }
      best ??= vids.firstWhere(
        (v) => v['type']?.toString() == 'Teaser',
        orElse: () => vids.first,
      );
      final key = best['key']?.toString();
      if (key != null && key.isNotEmpty) return key;
      return null;
    } catch (_) {
      return null;
    }
  }

  /// Year from a TMDB result's release_date (movie) or first_air_date (tv).
  static String? _tmdbYear(Map<String, dynamic> r) {
    final date = (r['release_date'] ?? r['first_air_date'])?.toString() ?? '';
    if (date.length >= 4) return date.substring(0, 4);
    return null;
  }

  // ── tiny JSON helpers (defensive against dynamic shapes) ──────────────────

  static Map<String, dynamic>? _asMap(dynamic v) => v is Map<String, dynamic>
      ? v
      : (v is Map ? Map<String, dynamic>.from(v) : null);

  static List<dynamic>? _asList(dynamic v) => v is List ? v : null;
}
