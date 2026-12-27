import 'package:flutter/material.dart';

import '../../core/media_server/media_server_api.dart';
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
  final MediaServerApi? client;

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
  bool _opening = false;

  /// The item as the server now says it is: marking it watched also drops the
  /// resume point, so the play button has to stop offering "Resume".
  late MediaItem _item = widget.item;
  bool _marking = false;

  /// The series' own seasons, and which one is being listed. A series used to be
  /// one flat list of every episode it ever had, which is unusable past the
  /// first couple of years of a show.
  List<MediaItem> _seasons = const [];
  MediaItem? _season;
  bool _loadingSeasons = false;
  String? _seasonsProblem;
  Future<List<MediaItem>>? _episodes;

  @override
  void initState() {
    super.initState();
    if (widget.item.type == 'Series') _loadSeasons();
  }

  Future<void> _loadSeasons() async {
    setState(() {
      _loadingSeasons = true;
      _seasonsProblem = null;
    });
    try {
      final seasons = await _client.seasons(widget.server, widget.item.id);
      if (!mounted) return;
      setState(() {
        _seasons = seasons;
        _loadingSeasons = false;
      });
      if (seasons.isEmpty) {
        // No season rows (an older Emby, or a server that models a series as
        // one run): fall back to the flat list rather than show nothing.
        setState(() {
          _episodes = _loadEpisodes();
        });
        return;
      }
      _choose(seasons.first, replaceSeasons: false);
    } on MediaServerException catch (e) {
      if (!mounted) return;
      setState(() {
        _seasonsProblem = e.message;
        _loadingSeasons = false;
      });
    }
  }

  void _choose(MediaItem season, {bool replaceSeasons = true}) {
    setState(() {
      if (replaceSeasons) _seasonsProblem = null;
      _season = season;
      _episodes = _loadEpisodes(season.id);
    });
  }

  Future<List<MediaItem>> _loadEpisodes([String? seasonId]) =>
      _client.episodes(widget.server, widget.item.id, seasonId: seasonId);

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
            if (_seasonsProblem case final problem?)
              _SeasonsProblem(
                message: problem,
                onRetry: _loadSeasons,
              )
            else if (_loadingSeasons)
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 20),
                child: LinearProgressIndicator(minHeight: 2),
              ),
            if (_seasons.length > 1)
              _SeasonPicker(
                seasons: _seasons,
                chosen: _season,
                onChosen: _choose,
              ),
            _EpisodeList(
              future: _episodes,
              onPlay: _play,
              onRetry: () {
                if (_season case final season?) {
                  _choose(season);
                } else {
                  _loadSeasons();
                }
              },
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

  /// Null while the season's episodes have not been asked for yet.
  final Future<List<MediaItem>>? future;
  final Future<void> Function(MediaItem item) onPlay;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final pending = future;
    if (pending == null) {
      return const Padding(
        padding: EdgeInsets.symmetric(horizontal: 20),
        child: LinearProgressIndicator(minHeight: 2),
      );
    }
    return FutureBuilder<List<MediaItem>>(
      future: pending,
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

/// The seasons of a series, as chips: one season is listed at a time, which is
/// how every other Jellyfin client shows a show with more than one.
class _SeasonPicker extends StatelessWidget {
  const _SeasonPicker({
    required this.seasons,
    required this.chosen,
    required this.onChosen,
  });

  final List<MediaItem> seasons;
  final MediaItem? chosen;
  final void Function(MediaItem season) onChosen;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return SizedBox(
      height: 48,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: seasons.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, i) {
          final season = seasons[i];
          // A Season reports its number as IndexNumber, which the client reads
          // into seasonNumber; the ordinal is the fallback if it did not.
          final number = season.seasonNumber ?? i + 1;
          return ChoiceChip(
            label: Text(l10n.mediaServerSeason(number)),
            selected: season.id == chosen?.id,
            onSelected: (_) => onChosen(season),
          );
        },
      ),
    );
  }
}

/// The seasons could not be read: say what the server said, and offer the retry
/// the rest of these screens offer.
class _SeasonsProblem extends StatelessWidget {
  const _SeasonsProblem({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              message,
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
}

