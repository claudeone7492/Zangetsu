import 'package:youtube_explode_dart/youtube_explode_dart.dart' as yt;

import 'youtube_gateway.dart';

/// [YoutubeGateway] over `youtube_explode_dart`.
///
/// One long-lived client: the package builds its own HTTP client per
/// `YoutubeExplode()`, and the source is asked for a search, then a detail, then
/// streams on every tap — creating and closing a client per call threw away
/// connections (and the visitor identity YouTube hands out) each time.
///
/// Search pagination is stateful on YouTube's side: the second page is fetched
/// with a continuation token that only exists on the first page's result
/// object. So the result list is kept per query and [search] walks it forward.
class YoutubeExplodeGateway implements YoutubeGateway {
  yt.YoutubeExplode? _client;
  String? _pagedQuery;
  yt.VideoSearchList? _paged;
  int _pagedPage = 0;

  yt.YoutubeExplode get _yt => _client ??= yt.YoutubeExplode();

  @override
  Future<List<YoutubeVideoInfo>> search(String query, {int page = 1}) async {
    if (page < 1) return const [];
    var list = _paged;
    if (_pagedQuery != query || list == null || page < _pagedPage) {
      list = await _yt.search.search(query);
      _pagedQuery = query;
      _paged = list;
      _pagedPage = 1;
    }
    while (_pagedPage < page) {
      final next = await list!.nextPage();
      if (next == null) {
        _pagedPage = page;
        return const [];
      }
      list = next;
      _paged = next;
      _pagedPage++;
    }
    return list!.map(_info).toList();
  }

  @override
  Future<YoutubeVideoInfo?> video(String id) async {
    if (id.isEmpty) return null;
    try {
      return _info(await _yt.videos.get(id));
    } catch (_) {
      // Unavailable, private, region-locked, or the bot check. A missing video
      // is a normal outcome here, not an exception the UI should see.
      return null;
    }
  }

  @override
  Future<List<YoutubeRendition>> renditions(String id) async {
    if (id.isEmpty) return const [];
    try {
      final manifest = await _yt.videos.streamsClient.getManifest(id);
      final out = <YoutubeRendition>[
        // HLS first: it is the only rendition a live broadcast has, and for a
        // normal video it adapts instead of pinning one quality.
        for (final hls in manifest.hls)
          YoutubeRendition(url: hls.url.toString(), label: 'Auto', hls: true),
        // Progressive muxed files, best quality first. These cap at 720p but
        // are a single URL, which is what a download wants.
        for (final muxed in manifest.muxed.sortByVideoQuality().reversed)
          YoutubeRendition(
            url: muxed.url.toString(),
            label: muxed.qualityLabel,
          ),
      ];
      return out;
    } catch (_) {
      return const [];
    }
  }

  @override
  void dispose() {
    _client?.close();
    _client = null;
    _paged = null;
    _pagedQuery = null;
    _pagedPage = 0;
  }

  YoutubeVideoInfo _info(yt.Video video) => YoutubeVideoInfo(
    id: video.id.value,
    title: video.title,
    author: video.author,
    description: video.description.isEmpty ? null : video.description,
    duration: video.duration,
    published: video.publishDate ?? video.uploadDate,
    thumbnail: video.thumbnails.highResUrl,
  );
}
