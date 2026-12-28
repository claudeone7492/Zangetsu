import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';

import '../../core/di/injector.dart';
import '../../core/live/epg_store.dart';
import '../../core/live/fixture_finder.dart';
import '../../core/live/live_playlist_store.dart';
import '../../core/live/m3u_playlist.dart';
import '../../core/live/sports_catalog.dart';
import '../../core/live/sports_feed.dart';
import '../../core/models/episode.dart';
import '../../core/models/media_item.dart';
import '../../core/models/video_source.dart';
import '../../core/playback/resume_store.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../core/ui/source_icon_tile.dart';
import '../../l10n/l10n.dart';
import '../player/player_screen.dart';

/// Opens the "which channel is this on" sheet for [item].
///
/// A sports fixture and the channel carrying it name each other nowhere: the
/// fixture says "Arsenal vs Chelsea, 20:00", the guide says "Premier League:
/// Arsenal v Chelsea". [FixtureFinder] makes the match; this sheet turns its
/// answer into something pressable, and pressing plays the channel.
Future<void> showFixtureChannelsSheet(BuildContext context, MediaItem item) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _FixtureChannelsSheet(item: item),
  );
}

class _FixtureChannelsSheet extends StatefulWidget {
  const _FixtureChannelsSheet({required this.item});

  final MediaItem item;

  @override
  State<_FixtureChannelsSheet> createState() => _FixtureChannelsSheetState();
}

class _FixtureChannelsSheetState extends State<_FixtureChannelsSheet> {
  List<FixtureChannel> _hits = const [];
  bool _loading = true;

  /// True when there is no guide at all, as opposed to a guide that simply
  /// doesn't list the match. The two deserve different words.
  bool _noGuide = false;

  @override
  void initState() {
    super.initState();
    unawaited(_find());
  }

  Future<void> _find() async {
    final hits = await _lookup();
    if (!mounted) return;
    setState(() {
      _hits = hits.hits;
      _noGuide = hits.noGuide;
      _loading = false;
    });
  }

  Future<({List<FixtureChannel> hits, bool noGuide})> _lookup() async {
    final store = sl.isRegistered<EpgStore>() ? sl<EpgStore>() : null;
    if (store == null || store.guide.isEmpty) {
      return (hits: const <FixtureChannel>[], noGuide: true);
    }
    final channels = await _playlistChannels();
    if (channels.isEmpty) {
      return (hits: const <FixtureChannel>[], noGuide: false);
    }
    final fixture = SportsFixture(
      title: widget.item.title,
      league: leagueFor(widget.item.title) ?? kOtherFootballLeague,
      channelName: widget.item.liveInfo ?? '',
      channelId: widget.item.id,
      start: widget.item.liveStartMs == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(
              widget.item.liveStartMs!,
              isUtc: true,
            ),
      isLive: SportsFeed.isLive(widget.item),
    );
    final hits = FixtureFinder.playlistChannels(
      fixture: fixture,
      guide: store.guide.programmes,
      channels: channels,
      resolveId: store.resolveChannelId,
    );
    return (hits: hits, noGuide: false);
  }

  /// Every channel the user's own playlists carry, flattened.
  ///
  /// A channel per playlist entry, which is what the Live TV page shows too —
  /// two playlists carrying the same stream would both match, and the finder
  /// keeps only the first.
  Future<List<FixtureChannelCandidate>> _playlistChannels() async {
    if (!sl.isRegistered<LivePlaylistStore>()) return const [];
    final store = sl<LivePlaylistStore>();
    final dio = sl<Dio>();
    final out = <FixtureChannelCandidate>[];
    for (final entry in store.entries) {
      List<M3uChannel> channels;
      try {
        channels = await store.channelsFor(entry, dio);
      } catch (_) {
        continue;
      }
      for (final channel in channels) {
        out.add(
          FixtureChannelCandidate(
            name: channel.name,
            url: channel.url,
            logo: channel.logo ?? '',
            tvgId: channel.tvgId,
            tvgName: channel.tvgName,
          ),
        );
      }
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Color(0xFF121212),
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Where to watch', style: AppText.title),
                  const SizedBox(height: 4),
                  Text(
                    widget.item.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.caption.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            if (_loading)
              const Padding(
                padding: EdgeInsets.all(28),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_hits.isEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
                child: Text(
                  _noGuide
                      ? context.l10n.liveNoGuideData
                      : 'No channel in your playlists is showing this match.',
                  style: AppText.body.copyWith(color: AppColors.textSecondary),
                ),
              )
            else
              Flexible(
                child: ListView.builder(
                  shrinkWrap: true,
                  padding: const EdgeInsets.only(bottom: 16),
                  itemCount: _hits.length,
                  itemBuilder: (context, i) {
                    final hit = _hits[i];
                    return ListTile(
                      onTap: () => _play(hit),
                      leading: SourceIconTile(
                        name: hit.name,
                        icon: hit.logo.isEmpty ? null : hit.logo,
                        size: 30,
                      ),
                      title: Text(hit.name, style: AppText.body),
                      subtitle: Text(
                        hit.subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.caption.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                      trailing: Text(
                        hit.score >= 2 ? 'match' : 'likely',
                        style: AppText.caption.copyWith(
                          color: hit.score >= 2
                              ? AppColors.accent
                              : AppColors.textTertiary,
                        ),
                      ),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }

  /// Opens the channel straight in the player — it is a live stream, so there
  /// is no detail page to visit in between.
  Future<void> _play(FixtureChannel hit) async {
    Navigator.of(context).pop();
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PlayerScreen(
          sourceId: LivePlaylistStore.sourceId,
          episodes: [
            Episode(id: hit.url, title: hit.name, url: hit.url),
          ],
          startIndex: 0,
          resume: sl<ResumeStore>(),
          resolveSources: (_) async => [
            VideoSource(
              url: hit.url,
              quality: 'live',
              label: hit.name,
              container: hit.url.contains('.m3u8')
                  ? SourceContainer.hls
                  : SourceContainer.unknown,
            ),
          ],
          showTitle: hit.name,
          cover: hit.logo.isEmpty ? null : hit.logo,
        ),
      ),
    );
  }
}
