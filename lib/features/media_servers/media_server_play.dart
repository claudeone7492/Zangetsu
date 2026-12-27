import 'package:flutter/material.dart';

import '../../core/di/injector.dart';
import '../../core/media_server/media_server_api.dart';
import '../../core/media_server/media_server_models.dart';
import '../../core/media_server/media_server_progress.dart';
import '../../core/media_server/media_server_store.dart';
import '../../core/models/episode.dart';
import '../../core/models/video_source.dart';
import '../../core/playback/resume_store.dart';
import '../../core/theme/app_colors.dart';
import '../player/player_screen.dart';

/// Everything a media-server play needs before the player opens: the stream, the
/// queue the player pages through, and the seam that reports back to the server.
class MediaServerPlay {
  const MediaServerPlay({
    required this.source,
    required this.episodes,
    required this.progress,
    required this.title,
  });

  final VideoSource source;
  final List<Episode> episodes;

  /// The player reports where it is through this, so the server's Continue
  /// watching row and the played flags follow the viewer.
  final MediaServerProgress progress;
  final String title;
}

/// The half of opening a player that needs no [BuildContext]: asks the server
/// how to play [item] and builds the source, the episode queue and the progress
/// seam out of its answer. Split out from [playMediaServerItem] so the wiring
/// can be tested without standing up the player.
Future<MediaServerPlay> prepareMediaServerPlay({
  required MediaServer server,
  required MediaItem item,
  MediaServerApi? client,
  String? showTitle,
  List<MediaItem> queue = const [],
}) async {
  final api = client ?? MediaServerStore.clientFor(server);
  final target = await api.playbackTarget(
    server,
    item.id,
    startAt: item.resumePosition,
  );
  return MediaServerPlay(
    source: VideoSource(
      url: target.url,
      label: item.name,
      headers: target.headers,
      container: target.hls ? SourceContainer.hls : SourceContainer.unknown,
    ),
    episodes: [
      for (final entry in queue)
        Episode(
          id: entry.id,
          title: entry.name,
          number: (entry.episodeNumber ?? 0).toDouble(),
          url: entry.id,
          season: entry.seasonNumber ?? 0,
        ),
    ],
    progress: MediaServerProgress(
      server: server,
      item: item,
      client: api,
      mediaSourceId: target.mediaSourceId,
    ),
    title: showTitle ?? item.seriesName ?? item.name,
  );
}

/// The player for one planned play.
///
/// The seam the player reports through is set here and nowhere else: every
/// media-server play that reaches the player arrives reporting its position,
/// which is what moves the server's Continue-watching row and played flags.
PlayerScreen mediaServerPlayer(
  MediaServerPlay play, {
  required ResumeStore resume,
  int startIndex = 0,
  Duration resumePosition = Duration.zero,
}) => PlayerScreen(
  sourceId: 'media_server',
  resume: resume,
  progress: play.progress,
  resolveSources: (_) async => [play.source],
  initialSource: play.source,
  episodes: play.episodes,
  startIndex: startIndex,
  resumePosition: resumePosition,
  showTitle: play.title,
  peek: true,
);

/// Opens [item] on [server] in the app's own player.
///
/// The address the player gets is the server's: a static stream of the file
/// when it can be read as it is, an HLS transcode when it cannot. Either way
/// the token travels in a header, so the player never sees a signed-in URL that
/// could end up in a log. The player reports playback back through
/// [MediaServerProgress], which is what moves the server's own watch state.
Future<void> playMediaServerItem({
  required BuildContext context,
  required MediaServer server,
  required MediaItem item,
  String? showTitle,
  List<MediaItem> queue = const [],
  int queueIndex = 0,
}) async {
  await MediaServerStore.deviceId();
  final play = await prepareMediaServerPlay(
    server: server,
    item: item,
    showTitle: showTitle,
    queue: queue,
  );
  if (!context.mounted) return;
  await Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) => mediaServerPlayer(
        play,
        resume: sl<ResumeStore>(),
        startIndex: queue.isEmpty ? 0 : queueIndex,
        resumePosition: item.resumePosition ?? Duration.zero,
      ),
    ),
  );
}

/// A poster card for one item, or a titled placeholder when the server has no
/// artwork for it (a library with no images is common).
class MediaServerPoster extends StatelessWidget {
  const MediaServerPoster({
    super.key,
    required this.server,
    required this.item,
    this.width = 120,
  });

  final MediaServer server;
  final MediaItem item;
  final double width;

  @override
  Widget build(BuildContext context) {
    final client = MediaServerStore.clientFor(server);
    final height = width * 1.5;
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: SizedBox(
        width: width,
        height: height,
        child: item.imageTag == null
            ? _placeholder()
            : Image.network(
                client.imageUrl(item.id, width: (width * 2).round()).toString(),
                headers: client.imageHeaders(server),
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => _placeholder(),
              ),
      ),
    );
  }

  // The name is already under every card, so a posterless item shows an icon
  // rather than saying its name twice.
  Widget _placeholder() => Container(
    color: AppColors.surface2,
    alignment: Alignment.center,
    child: Icon(Icons.movie_outlined, color: AppColors.textSecondary),
  );
}
