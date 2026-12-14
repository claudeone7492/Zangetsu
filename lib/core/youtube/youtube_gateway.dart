/// The seam between the YouTube source and the extraction library.
///
/// The provider itself only needs three questions answered — what does a search
/// return, what is this video, what can play it — so it depends on this narrow
/// interface instead of on `youtube_explode_dart` directly. That keeps the
/// mapping logic (handles, models, quality ordering) testable with a fake, with
/// no network and no YouTube bot-check in the way.
library;

/// One YouTube video, reduced to what a catalogue row needs.
class YoutubeVideoInfo {
  const YoutubeVideoInfo({
    required this.id,
    required this.title,
    required this.author,
    this.description,
    this.duration,
    this.published,
    this.thumbnail,
  });

  final String id;
  final String title;
  final String author;
  final String? description;
  final Duration? duration;
  final DateTime? published;
  final String? thumbnail;
}

/// One playable rendition of a video.
///
/// [hls] is the muxed adaptive playlist YouTube serves for every video (and the
/// only thing a live broadcast has); the non-HLS renditions are the progressive
/// muxed files, which cap at 720p but are what offline downloads want.
class YoutubeRendition {
  const YoutubeRendition({
    required this.url,
    required this.label,
    this.hls = false,
  });

  final String url;
  final String label;
  final bool hls;
}

/// Everything the YouTube source asks of YouTube.
abstract class YoutubeGateway {
  /// Search results for [query]. Pages are 1-based; a page past the end is an
  /// empty list, not an error.
  Future<List<YoutubeVideoInfo>> search(String query, {int page = 1});

  /// Metadata for one video, or null when YouTube says it isn't available
  /// (private, removed, region-locked, or bot-gated).
  Future<YoutubeVideoInfo?> video(String id);

  /// Playable renditions, best first. Empty when nothing resolved.
  Future<List<YoutubeRendition>> renditions(String id);

  /// Releases any HTTP client the implementation holds.
  void dispose();
}
