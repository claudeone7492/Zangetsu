import 'package:flutter/material.dart';

import '../../core/di/injector.dart';
import '../../core/media_server/media_server_models.dart';
import '../../core/media_server/media_server_store.dart';
import '../../core/models/episode.dart';
import '../../core/models/video_source.dart';
import '../../core/playback/resume_store.dart';
import '../../core/theme/app_colors.dart';
import '../player/player_screen.dart';

/// Opens [item] on [server] in the app's own player.
///
/// The address the player gets is the server's: a static stream of the file
/// when it can be read as it is, an HLS transcode when it cannot. Either way
/// the token travels in a header, so the player never sees a signed-in URL that
/// could end up in a log.
Future<void> playMediaServerItem({
  required BuildContext context,
  required MediaServer server,
  required MediaItem item,
  String? showTitle,
  List<MediaItem> queue = const [],
  int queueIndex = 0,
}) async {
  await MediaServerStore.deviceId();
  final client = MediaServerStore.clientFor(server);
  final target = await client.playbackTarget(
    server,
    item.id,
    startAt: item.resumePosition,
  );
  if (!context.mounted) return;
  final source = VideoSource(
    url: target.url,
    label: item.name,
    headers: target.headers,
    container: target.hls ? SourceContainer.hls : SourceContainer.unknown,
  );
  final episodes = [
    for (final entry in queue)
      Episode(
        id: entry.id,
        title: entry.name,
        number: (entry.episodeNumber ?? 0).toDouble(),
        url: entry.id,
        season: entry.seasonNumber ?? 0,
      ),
  ];
  await Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) => PlayerScreen(
        sourceId: 'media_server',
        resume: sl<ResumeStore>(),
        resolveSources: (_) async => [source],
        initialSource: source,
        episodes: episodes,
        startIndex: queue.isEmpty ? 0 : queueIndex,
        resumePosition: item.resumePosition ?? Duration.zero,
        showTitle: showTitle ?? item.seriesName ?? item.name,
        peek: true,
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
