import 'media_server_models.dart';

/// What a media server has to answer for the browse and playback screens,
/// whichever vendor it is.
///
/// Jellyfin and Emby share one dialect ([JellyfinClient]); Plex has its own
/// ([PlexClient]). The screens only ever talk to this surface, so adding a
/// vendor is a new implementation and one line in `MediaServerStore.clientFor`.
abstract interface class MediaServerApi {
  Future<List<MediaLibrary>> libraries(MediaServer server);

  Future<List<MediaItem>> children(
    MediaServer server,
    String parentId, {
    Set<String> types,
    String sortBy,
    int limit,
  });

  Future<List<MediaItem>> resume(MediaServer server, {int limit});

  Future<List<MediaItem>> nextUp(MediaServer server, {int limit});

  Future<MediaItem> item(MediaServer server, String id);

  Future<List<MediaItem>> search(
    MediaServer server,
    String term, {
    Set<String> types,
    int limit,
  });

  Future<List<MediaItem>> seasons(MediaServer server, String seriesId);

  Future<List<MediaItem>> episodes(
    MediaServer server,
    String seriesId, {
    String? seasonId,
  });

  /// The server's live channels, when it has a tuner attached. Servers with no
  /// Live TV answer an empty list rather than an error.
  Future<List<MediaItem>> liveChannels(MediaServer server, {int limit});

  /// What is on now, or next, across every channel.
  Future<List<MediaItem>> livePrograms(MediaServer server, {int limit});

  Future<PlaybackTarget> playbackTarget(
    MediaServer server,
    String itemId, {
    Duration? startAt,
  });

  Uri imageUrl(String itemId, {int width});

  Map<String, String> imageHeaders(MediaServer server);

  Future<void> setPlayed(MediaServer server, String itemId, bool played);

  Future<void> reportPlayback(
    MediaServer server,
    String itemId, {
    required PlaybackReport report,
    Duration position,
    String? mediaSourceId,
  });

  void close();
}
