import '../models/episode.dart';
import '../models/home_section.dart';
import '../models/media_detail.dart';
import '../models/media_item.dart';
import '../models/provider_info.dart';
import '../models/video_source.dart';
import '../provider/base_provider.dart';
import 'youtube_explode_gateway.dart';
import 'youtube_gateway.dart';

/// YouTube as a first-class source.
///
/// A native Dart source rather than a `providers/*.js` extension: playback
/// needs signature deciphering and a real HTTP session, which the JS sandbox
/// has no business doing. It plugs into the same contract as every other
/// source, so search, the detail screen, the player, downloads and the TV
/// layout all work without a YouTube-specific screen anywhere.
///
/// Handles are `yt:<videoId>` — the same shape the short-drama catalogues use
/// (`rs:`, `pd:`), so nothing downstream has to learn a new URL grammar.
class YoutubeProvider implements BaseProvider {
  YoutubeProvider({YoutubeGateway? gateway})
    : _gateway = gateway ?? YoutubeExplodeGateway();

  final YoutubeGateway _gateway;

  /// Source id. Named [id] rather than `sourceId` because the instance getter
  /// below already owns that name (Dart forbids a static and an instance member
  /// sharing one).
  static const String id = 'youtube';
  static const String handlePrefix = 'yt:';
  static const String site = 'https://www.youtube.com';

  static String handleFor(String videoId) => '$handlePrefix$videoId';

  /// The video id inside a `yt:` handle, or null for anything else — including
  /// the plain `youtube.com/watch?v=` links a user may paste.
  static String? videoIdOf(String url) {
    final raw = url.trim();
    if (raw.startsWith(handlePrefix)) {
      final id = raw.substring(handlePrefix.length);
      return id.isEmpty ? null : id;
    }
    final parsed = Uri.tryParse(raw);
    if (parsed == null) return null;
    if (parsed.host.endsWith('youtu.be')) {
      final id = parsed.pathSegments.isEmpty ? '' : parsed.pathSegments.first;
      return id.isEmpty ? null : id;
    }
    if (parsed.host.endsWith('youtube.com')) {
      final v = parsed.queryParameters['v'];
      return (v == null || v.isEmpty) ? null : v;
    }
    return null;
  }

  @override
  String get sourceId => id;

  @override
  String get displayName => 'YouTube';

  @override
  Future<ProviderInfo> getInfo() async => const ProviderInfo(
    name: 'YouTube',
    lang: 'en',
    baseUrl: site,
    logo: '$site/s/desktop/favicon.ico',
    type: ProviderType.movie,
    version: '1.0.0',
  );

  /// No Home rails: a YouTube row set is a recommendation feed, and the honest
  /// version of that needs the signed-in browse feed. Search is what this
  /// source is for, and it is what the search screen fans out to.
  @override
  Future<List<HomeSection>?> getHome({String category = 'sub'}) async => null;

  @override
  Future<List<MediaItem>> popular({
    String category = 'sub',
    int dateRange = 7,
    int page = 1,
  }) async => const [];

  @override
  Future<List<MediaItem>> search(
    String query,
    int page, {
    String category = '',
  }) async {
    if (query.trim().isEmpty) return const [];
    final hits = await _gateway.search(query, page: page);
    return [for (final v in hits) _item(v)];
  }

  @override
  Future<MediaDetail> getDetail(String url, {String category = 'sub'}) async {
    final id = videoIdOf(url);
    final video = id == null ? null : await _gateway.video(id);
    if (video == null) {
      throw StateError('YouTube video unavailable: $url');
    }
    final handle = handleFor(video.id);
    return MediaDetail(
      id: handle,
      title: video.title,
      cover: video.thumbnail,
      url: handle,
      description: video.description,
      year: video.published?.year.toString(),
      durationMins: video.duration?.inMinutes,
      type: ProviderType.movie,
      sourceId: YoutubeProvider.id,
      // One "episode" per video: the player wants a leaf to tap, and a single
      // video is exactly that. Numbered 1 so nothing has to special-case a
      // seasonless item.
      episodes: [_episode(video)],
    );
  }

  @override
  Future<List<Episode>> getEpisodes(
    String url, {
    String category = 'sub',
  }) async {
    final id = videoIdOf(url);
    final video = id == null ? null : await _gateway.video(id);
    return video == null ? const [] : [_episode(video)];
  }

  @override
  Future<List<VideoSource>> getVideoSources(
    String episodeUrl, {
    bool fast = false,
  }) async {
    final id = videoIdOf(episodeUrl);
    if (id == null) return const [];
    final renditions = await _gateway.renditions(id);
    return [
      for (final r in renditions)
        VideoSource(
          url: r.url,
          quality: r.hls ? null : r.label,
          label: r.hls ? 'YouTube · Auto' : 'YouTube · ${r.label}',
          container: r.hls ? SourceContainer.hls : SourceContainer.mp4,
        ),
    ];
  }

  MediaItem _item(YoutubeVideoInfo v) => MediaItem(
    id: handleFor(v.id),
    title: v.title,
    cover: v.thumbnail,
    url: handleFor(v.id),
    type: ProviderType.movie,
    sourceId: id,
    description: v.author,
    year: v.published?.year,
  );

  Episode _episode(YoutubeVideoInfo v) => Episode(
    id: handleFor(v.id),
    title: v.title,
    number: 1,
    url: handleFor(v.id),
    thumbnail: v.thumbnail,
    runtimeMinutes: v.duration?.inMinutes,
    description: v.author,
  );
}
