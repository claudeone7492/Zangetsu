import 'package:flutter/material.dart';

import '../../core/media_server/jellyfin_client.dart';
import '../../core/media_server/media_server_models.dart';
import '../../core/media_server/media_server_store.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../l10n/l10n.dart';
import 'media_server_play.dart';

/// A film or a series, opened: the film plays from here; a series lists its
/// seasons, and the chosen season its episodes, each one a tap from playing.
///
/// The app bar carries the one thing this screen changes on the server: whether
/// the item counts as watched. Jellyfin's own apps read that flag, and its
/// Continue-watching row drops the item once it is set.
class MediaServerDetailScreen extends StatefulWidget {
  const MediaServerDetailScreen({
    super.key,
    required this.server,
    required this.item,
    this.client,
  });

  final MediaServer server;
  final MediaItem item;

  /// Injected by tests; the app builds one from the stored token.
  final JellyfinClient? client;

  static Route<void> route({
    required MediaServer server,
    required MediaItem item,
  }) => MaterialPageRoute(
    builder: (_) => MediaServerDetailScreen(server: server, item: item),
  );

  @override
  State<MediaServerDetailScreen> createState() => _MediaServerDetailScreenState();
}

class _MediaServerDetailScreenState extends State<MediaServerDetailScreen> {
  late final _client =
      widget.client ?? MediaServerStore.clientFor(widget.server);
  Future<List<MediaItem>>? _episodes;
  bool _opening = false;

  /// The item as the server now says it is: marking it watched also drops the
  /// resume point, so the play button has to stop offering "Resume".
  late MediaItem _item = widget.item;
  bool _marking = false;

  @override
  void initState() {
    super.initState();
    if (widget.item.type == 'Series') _episodes = _loadEpisodes();
  }

  Future<List<MediaItem>> _loadEpisodes() =>
      _client.episodes(widget.server, widget.item.id);

  /// Marks the item watched on the server, or unwatched again. The server is
  /// the record: the flag survives this screen, and every other Jellyfin app in
  /// the house reads it.
  Future<void> _toggleWatched() async {
    final l10n = context.l10n;
    final next = !_item.played;
    setState(() => _marking = true);
    try {
      await _client.setPlayed(widget.server, _item.id, next);
      if (!mounted) return;
      setState(() => _item = _item.copyWith(played: next, clearResume: next));
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(next ? l10n.markedAsWatched : l10n.markedUnwatched),
        ),
      );
    } on MediaServerException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message), backgroundColor: AppColors.danger),
      );
    } finally {
      if (mounted) setState(() => _marking = false);
    }
  }

  Future<void> _play(MediaItem item) async {
    setState(() => _opening = true);
    try {
      await playMediaServerItem(
        context: context,
        server: widget.server,
        item: item,
        showTitle: widget.item.name,
      );
    } on MediaServerException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message), backgroundColor: AppColors.danger),
        );
      }
    } finally {
      if (mounted) setState(() => _opening = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final item = _item;
    return Scaffold(
      appBar: AppBar(
        title: Text(item.name),
        actions: [
          if (item.isPlayable)
            IconButton(
              tooltip: l10n.mediaServerWatched,
              onPressed: _marking ? null : _toggleWatched,
              icon: Icon(
                item.played
                    ? Icons.check_circle_rounded
                    : Icons.check_circle_outline_rounded,
                color: item.played ? AppColors.accent : null,
              ),
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 40),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                MediaServerPoster(
                  server: widget.server,
                  item: item,
                  width: 130,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(item.name, style: AppText.headline),
                      const SizedBox(height: 4),
                      Text(
                        _subtitle(item),
                        style: AppText.caption,
                      ),
                      const SizedBox(height: 12),
                      if (item.isPlayable)
                        FilledButton.icon(
                          onPressed: _opening ? null : () => _play(item),
                          icon: _opening
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.play_arrow_rounded),
                          label: Text(
                            item.resumePosition == null
                                ? l10n.mediaServerPlay
                                : l10n.mediaServerResume,
                          ),
                        ),
                      if (item.played)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Row(
                            children: [
                              Icon(
                                Icons.check_circle_rounded,
                                size: 16,
                                color: AppColors.accent,
                              ),
                              const SizedBox(width: 6),
                              Text(l10n.mediaServerWatched, style: AppText.caption),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (item.overview case final overview? when overview.trim().isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              child: Text(overview, style: AppText.body),
            ),
          if (item.type == 'Series') ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
              child: Text(l10n.mediaServerEpisodes, style: AppText.headline),
            ),
            _EpisodeList(
              future: _episodes ??= _loadEpisodes(),
              onPlay: _play,
              onRetry: () => setState(() => _episodes = _loadEpisodes()),
            ),
          ],
        ],
      ),
    );
  }

  String _subtitle(MediaItem item) {
    final parts = <String>[
      if (item.year != null) '${item.year}',
      if (item.episodeCode != null) item.episodeCode!,
      if (item.runTime != null) '${item.runTime!.inMinutes} min',
    ];
    return parts.join(' · ');
  }
}

class _EpisodeList extends StatelessWidget {
  const _EpisodeList({
    required this.future,
    required this.onPlay,
    required this.onRetry,
  });

  final Future<List<MediaItem>> future;
  final Future<void> Function(MediaItem item) onPlay;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<MediaItem>>(
      future: future,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    '${snapshot.error}',
                    style: AppText.caption.copyWith(color: AppColors.danger),
                  ),
                ),
                TextButton(
                  onPressed: onRetry,
                  child: Text(context.l10n.retry),
                ),
              ],
            ),
          );
        }
        final episodes = snapshot.data;
        if (episodes == null) {
          return const Padding(
            padding: EdgeInsets.symmetric(horizontal: 20),
            child: LinearProgressIndicator(minHeight: 2),
          );
        }
        if (episodes.isEmpty) {
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Text(context.l10n.mediaServerEmpty, style: AppText.caption),
          );
        }
        return Column(
          children: [
            for (final (i, episode) in episodes.indexed)
              ListTile(
                onTap: episode.isPlayable ? () => onPlay(episode) : null,
                leading: SizedBox(
                  width: 44,
                  child: Text(
                    episode.episodeCode ?? '${i + 1}',
                    style: AppText.caption,
                  ),
                ),
                title: Text(episode.name, style: AppText.body),
                subtitle: episode.overview == null
                    ? null
                    : Text(
                        episode.overview!,
                        style: AppText.caption,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                trailing: episode.played
                    ? Icon(
                        Icons.check_circle_rounded,
                        size: 18,
                        color: AppColors.accent,
                      )
                    : const Icon(Icons.play_arrow_rounded),
              ),
          ],
        );
      },
    );
  }
}
