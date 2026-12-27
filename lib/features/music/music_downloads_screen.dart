import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../core/cache/media_cache.dart';
import '../../core/music/music_downloads.dart';
import '../../core/music/music_download_store.dart';
import '../../core/music/music_player.dart';
import '../../core/music/music_track.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../l10n/l10n.dart';
import 'music_focus.dart';
import 'music_now_playing_screen.dart';

/// Everything the music engine has put on disk, with the queue state the
/// engine already tracks: queued, running with a byte count, failed, done.
///
/// Playing a row hands the whole list to [MusicPlayer], which resolves each id
/// through [MusicDownloads.localPathFor] first — so this is the offline path,
/// not a second downloader.
class MusicDownloadsScreen extends StatelessWidget {
  const MusicDownloadsScreen({
    super.key,
    this.items,
    this.onPlay,
    this.onDelete,
    this.onRetry,
    this.onClearFinished,
  });

  /// Injected in tests; the live store otherwise.
  final List<DownloadItem>? items;
  final void Function(List<DownloadItem> items, int index)? onPlay;
  final Future<void> Function(DownloadItem item)? onDelete;
  final Future<void> Function(DownloadItem item)? onRetry;
  final Future<void> Function()? onClearFinished;

  static Route<void> route() =>
      MaterialPageRoute(builder: (_) => const MusicDownloadsScreen());

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.defaultBg,
      appBar: AppBar(
        backgroundColor: AppColors.defaultBg,
        title: Text(context.l10n.downloads, style: AppText.title),
        actions: [
          ListenableBuilder(
            listenable: Downloads.instance,
            builder: (context, _) {
              final hasFinished = (items ?? Downloads.instance.musicItems).any(
                (i) => i.done,
              );
              if (!hasFinished) return const SizedBox.shrink();
              return TextButton(
                onPressed: () =>
                    (onClearFinished ?? Downloads.instance.clearFinished)(),
                child: Text(context.l10n.clear),
              );
            },
          ),
        ],
      ),
      body: ListenableBuilder(
        listenable: Downloads.instance,
        builder: (context, _) {
          final list = items ?? Downloads.instance.musicItems;
          if (list.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 32),
                child: Text(
                  context.l10n.musicDownloadsEmpty,
                  style: AppText.caption,
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }
          final done = list.where((i) => i.done).toList();
          final total = list
              .where((i) => i.done)
              .fold<int>(0, (sum, i) => sum + i.received);
          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                child: Row(
                  children: [
                    Text(
                      '${done.length}/${list.length}',
                      style: AppText.caption,
                    ),
                    const Spacer(),
                    if (total > 0)
                      Text(
                        MediaCache.formatBytes(total),
                        style: AppText.caption,
                      ),
                  ],
                ),
              ),
              Expanded(
                child: ListView.builder(
                  itemCount: list.length,
                  itemBuilder: (context, i) => _Row(
                    item: list[i],
                    onPlay: () => _play(context, list, i),
                    onDelete: onDelete ?? Downloads.instance.remove,
                    onRetry: onRetry ?? Downloads.instance.retry,
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _play(
    BuildContext context,
    List<DownloadItem> list,
    int index,
  ) async {
    if (onPlay != null) return onPlay!(list, index);
    final tracks = [for (final i in list) MusicDownloads.trackOf(i)];
    await MusicPlayer.instance.playQueue(tracks, start: index);
    if (!context.mounted) return;
    await Navigator.of(context).push(MusicNowPlayingScreen.route());
  }
}

class _Row extends StatelessWidget {
  const _Row({
    required this.item,
    required this.onPlay,
    required this.onDelete,
    required this.onRetry,
  });

  final DownloadItem item;
  final VoidCallback onPlay;
  final Future<void> Function(DownloadItem) onDelete;
  final Future<void> Function(DownloadItem) onRetry;

  @override
  Widget build(BuildContext context) {
    final track = MusicDownloads.trackOf(item);
    return MusicTap(
      onTap: onPlay,
      label: track.title,
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16),
        leading: _Cover(track: track),
        title: Text(
          track.title,
          style: AppText.body,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        subtitle: Text(
          track.artist,
          style: AppText.caption,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _Status(item: item, onRetry: () => onRetry(item)),
            IconButton(
              tooltip: context.l10n.delete,
              icon: const Icon(Icons.delete_outline_rounded),
              onPressed: () => onDelete(item),
            ),
          ],
        ),
      ),
    );
  }
}

class _Cover extends StatelessWidget {
  const _Cover({required this.track});

  final MusicTrack track;

  @override
  Widget build(BuildContext context) {
    const size = 48.0;
    if (track.coverUrl.isEmpty) {
      return const SizedBox(
        width: size,
        height: size,
        child: Icon(Icons.music_note_rounded),
      );
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(6),
      child: CachedNetworkImage(
        imageUrl: track.coverUrl,
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorWidget: (_, _, _) => const SizedBox(
          width: size,
          height: size,
          child: Icon(Icons.music_note_rounded),
        ),
      ),
    );
  }
}

class _Status extends StatelessWidget {
  const _Status({required this.item, required this.onRetry});

  final DownloadItem item;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    switch (item.status) {
      case DownloadStatus.done:
        return Text(
          MediaCache.formatBytes(item.received),
          style: AppText.caption,
        );
      case DownloadStatus.failed:
        return IconButton(
          tooltip: context.l10n.retry,
          icon: const Icon(Icons.refresh_rounded, color: AppColors.danger),
          onPressed: onRetry,
        );
      case DownloadStatus.queued:
        return Text(context.l10n.musicDownloadQueued, style: AppText.caption);
      case DownloadStatus.running:
        final p = item.progress;
        return SizedBox(
          width: 28,
          height: 28,
          child: CircularProgressIndicator(value: p, strokeWidth: 2.5),
        );
    }
  }
}
