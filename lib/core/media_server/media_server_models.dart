/// What a household media server hands the app: the server itself, its
/// libraries, and the films and episodes inside them.
///
/// This is the Jellyfin/Emby shape, which both servers share (Emby is the
/// upstream Jellyfin forked from, and the endpoints below are identical for the
/// calls used here). Plex answers a different dialect — see `PlexClient`, which
/// maps its answers onto the same models.
library;

enum MediaServerKind { jellyfin, emby, plex }

/// How a server's library is laid out, from its `CollectionType`.
enum LibraryKind { movies, shows, music, books, mixed, unknown }

LibraryKind libraryKindOf(String? collectionType) => switch (collectionType) {
  'movies' => LibraryKind.movies,
  'tvshows' => LibraryKind.shows,
  'music' => LibraryKind.music,
  'books' => LibraryKind.books,
  'mixed' => LibraryKind.mixed,
  _ => LibraryKind.unknown,
};

/// A server the user added. [token] is the device's own access token, minted at
/// sign-in and valid until an admin revokes it.
class MediaServer {
  const MediaServer({
    required this.id,
    required this.kind,
    required this.name,
    required this.url,
    required this.userId,
    required this.userName,
    required this.token,
    this.version = '',
  });

  final String id;
  final MediaServerKind kind;

  /// The server's own name, as it reports it.
  final String name;

  /// Its address without a trailing slash.
  final String url;
  final String userId;
  final String userName;
  final String token;
  final String version;

  String get host {
    final u = Uri.tryParse(url);
    return u == null ? url : (u.host.isEmpty ? url : u.host);
  }

  MediaServer copyWith({String? name, String? url, String? token, String? userId, String? userName, String? version}) =>
      MediaServer(
        id: id,
        kind: kind,
        name: name ?? this.name,
        url: url ?? this.url,
        userId: userId ?? this.userId,
        userName: userName ?? this.userName,
        token: token ?? this.token,
        version: version ?? this.version,
      );

  Map<String, Object?> toJson() => {
    'id': id,
    'kind': kind.name,
    'name': name,
    'url': url,
    'userId': userId,
    'userName': userName,
    'token': token,
    'version': version,
  };

  static MediaServer? fromJson(Map<String, Object?> json) {
    final id = json['id'] as String?;
    final url = json['url'] as String?;
    if (id == null || url == null) return null;
    return MediaServer(
      id: id,
      kind: MediaServerKind.values.firstWhere(
        (k) => k.name == json['kind'],
        orElse: () => MediaServerKind.jellyfin,
      ),
      name: json['name'] as String? ?? '',
      url: url,
      userId: json['userId'] as String? ?? '',
      userName: json['userName'] as String? ?? '',
      token: json['token'] as String? ?? '',
      version: json['version'] as String? ?? '',
    );
  }
}

/// One library on a server — "Films", "TV Shows", "Music".
class MediaLibrary {
  const MediaLibrary({
    required this.id,
    required this.name,
    required this.kind,
    this.imageTag,
  });

  final String id;
  final String name;
  final LibraryKind kind;

  /// The tagged image URL Jellyfin hands out; null when the library has none.
  final String? imageTag;

  bool get wantsPosters => kind == LibraryKind.movies || kind == LibraryKind.shows;
}

/// A film, series or episode as the browse screens show it.
class MediaItem {
  const MediaItem({
    required this.id,
    required this.name,
    required this.type,
    this.seriesId,
    this.seriesName,
    this.seasonId,
    this.seasonNumber,
    this.episodeNumber,
    this.year,
    this.overview,
    this.runTime,
    this.imageTag,
    this.backdropTag,
    this.played = false,
    this.resumePosition,
  });

  final String id;
  final String name;

  /// Jellyfin's `Type`: `Movie`, `Series`, `Season`, `Episode`, `BoxSet`.
  final String type;
  final String? seriesId;
  final String? seriesName;
  final String? seasonId;
  final int? seasonNumber;
  final int? episodeNumber;
  final int? year;
  final String? overview;
  final Duration? runTime;
  final String? imageTag;
  final String? backdropTag;
  final bool played;

  /// Where playback stopped last time, when it did.
  final Duration? resumePosition;

  bool get isFolder =>
      type == 'Series' || type == 'Season' || type == 'BoxSet';
  bool get isPlayable => type == 'Movie' || type == 'Episode' || type == 'Video';

  /// A copy with the play state replaced. [clearResume] drops the resume point,
  /// which a null [resumePosition] cannot express on its own.
  MediaItem copyWith({
    bool? played,
    Duration? resumePosition,
    bool clearResume = false,
  }) => MediaItem(
    id: id,
    name: name,
    type: type,
    seriesId: seriesId,
    seriesName: seriesName,
    seasonId: seasonId,
    seasonNumber: seasonNumber,
    episodeNumber: episodeNumber,
    year: year,
    overview: overview,
    runTime: runTime,
    imageTag: imageTag,
    backdropTag: backdropTag,
    played: played ?? this.played,
    resumePosition: clearResume ? null : (resumePosition ?? this.resumePosition),
  );

  /// `S2E4` for an episode, so a list of them reads at a glance.
  String? get episodeCode {
    final s = seasonNumber;
    final e = episodeNumber;
    if (s == null || e == null) return null;
    return 'S${s.toString().padLeft(2, '0')}E${e.toString().padLeft(2, '0')}';
  }
}

/// Where a playable item's bytes come from.
class PlaybackTarget {
  const PlaybackTarget({
    required this.url,
    required this.headers,
    required this.hls,
    this.mediaSourceId,
  });

  final String url;
  final Map<String, String> headers;

  /// True when [url] is a playlist the player must treat as HLS. A transcode
  /// is packaged that way; a direct play is not, whatever its container.
  final bool hls;
  final String? mediaSourceId;
}

/// What the player has to say about the item it is playing.
///
/// Jellyfin and Emby both take these on the same paths with the same bodies;
/// nothing outside them is read. Pausing is not its own path — it is
/// [progress] with `IsPaused` set — which is why it is an event here rather
/// than a flag on a single call.
enum PlaybackReport {
  /// Playback began: opens the session the rest of the reports belong to.
  started,

  /// Playback is at the reported position and moving.
  progress,

  /// Playback is held at the reported position.
  paused,

  /// Playback ended at the reported position.
  stopped,
}

/// A server could not be reached, refused the sign-in, or answered something
/// this app does not understand. [message] is already fit for the screen.
class MediaServerException implements Exception {
  const MediaServerException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}
