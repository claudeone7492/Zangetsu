import 'package:flutter/material.dart';

import '../../core/music/music_library.dart';
import '../../core/music/music_player.dart';
import '../../core/music/music_track.dart';
import '../../core/music/yt_music.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../l10n/l10n.dart';
import 'music_collection_screen.dart';
import 'music_downloads_screen.dart';
import 'music_explore_screen.dart';
import 'music_focus.dart';
import 'music_history_screen.dart';
import 'music_liked_screen.dart';
import 'music_library_screen.dart';
import 'music_now_playing_screen.dart';
import 'music_playlist_screen.dart';
import 'music_search_screen.dart';
import 'music_ui.dart';

/// Music's front door, laid out the way VyseTV's `MusicPage` is: a search pill,
/// four quick tiles, what you played last, the mood chips, your own shelves and
/// then YouTube Music's home shelves underneath.
///
/// The old screen was a search box with three buttons under it, which made
/// everything the engine already knew — likes, playlists, history, saved
/// artists, moods, mixes — invisible until you guessed a query. Every section
/// here is a thing the library already holds; nothing is fetched to draw the
/// top half, so it fills in instantly and offline.
class MusicHomeScreen extends StatefulWidget {
  const MusicHomeScreen({super.key, this.home, this.onSearch});

  /// Injected so a test can answer without a network.
  final Future<YtHome> Function()? home;

  /// The search surface, pushed from the pill. Injected for the same reason.
  final WidgetBuilder? onSearch;

  static Route<void> route() =>
      MaterialPageRoute(builder: (_) => const MusicHomeScreen());

  @override
  State<MusicHomeScreen> createState() => _MusicHomeScreenState();
}

class _MusicHomeScreenState extends State<MusicHomeScreen> {
  late Future<YtHome> _home = _ask();

  Future<YtHome> _ask() => (widget.home ?? YtMusic.instance.home)();

  void _retry() => setState(() => _home = _ask());

  void _openSearch() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: widget.onSearch ?? (_) => const MusicSearchScreen(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        backgroundColor: AppColors.bg,
        title: Text(context.l10n.music, style: AppText.title),
        actions: [
          IconButton(
            tooltip: 'Downloads',
            icon: const Icon(Icons.download_rounded),
            onPressed: () =>
                Navigator.of(context).push(MusicDownloadsScreen.route()),
          ),
        ],
      ),
      body: FutureBuilder<YtHome>(
        future: _home,
        builder: (context, snap) {
          final home = snap.data;
          return ListView(
            padding: const EdgeInsets.only(bottom: 96),
            children: [
              _SearchPill(onTap: _openSearch),
              const _QuickTiles(),
              const _Recent(),
              if (home != null && home.moods.isNotEmpty) _Moods(moods: home.moods),
              const _Yours(),
              if (snap.hasError)
                _Trouble(onRetry: _retry)
              else if (home == null)
                const _Skeleton(rows: 3)
              else
                for (final shelf in home.shelves) _ShelfView(shelf: shelf),
            ],
          );
        },
      ),
    );
  }
}

class _SearchPill extends StatelessWidget {
  const _SearchPill({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
    child: MusicTap(
      onTap: onTap,
      radius: 16,
      label: 'Search music',
      child: Container(
        height: 48,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          children: [
            const Icon(Icons.search_rounded, size: 20, color: Colors.white54),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Songs, albums, artists, playlists',
                style: AppText.body.copyWith(color: Colors.white38),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Library, Browse, History, Liked — the four places music goes, each with the
/// count it currently holds so the tile says something before it is opened.
class _QuickTiles extends StatelessWidget {
  const _QuickTiles();

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: MusicLibrary.changes,
    builder: (context, _) {
      final saved =
          MusicLibrary.playlists.length +
          MusicLibrary.albums.length +
          MusicLibrary.artists.length +
          MusicLibrary.savedPlaylists.length;
      final tiles = <(IconData, String, String, VoidCallback)>[
        (
          Icons.library_music_rounded,
          'Library',
          '$saved saved',
          () => Navigator.of(context).push(MusicLibraryScreen.route()),
        ),
        (
          Icons.explore_rounded,
          'Browse',
          'Charts, moods, new releases',
          () => Navigator.of(context).push(MusicExploreScreen.route()),
        ),
        (
          Icons.history_rounded,
          'History',
          '${MusicLibrary.plays} plays',
          () => Navigator.of(context).push(MusicHistoryScreen.route()),
        ),
        (
          Icons.favorite_rounded,
          'Liked songs',
          songCount(MusicLibrary.likes.length),
          () => Navigator.of(context).push(MusicLikedScreen.route()),
        ),
      ];
      final cols = MediaQuery.sizeOf(context).width >= 700 ? 4 : 2;
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
        child: LayoutBuilder(
          builder: (context, c) {
            final w = (c.maxWidth - 12 * (cols - 1)) / cols;
            return Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                for (final (icon, title, sub, tap) in tiles)
                  SizedBox(width: w, child: _QuickTile(icon, title, sub, tap)),
              ],
            );
          },
        ),
      );
    },
  );
}

class _QuickTile extends StatelessWidget {
  const _QuickTile(this.icon, this.title, this.sub, this.onTap);

  final IconData icon;
  final String title;
  final String sub;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => MusicTap(
    onTap: onTap,
    radius: 18,
    label: title,
    child: Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(15),
              color: AppColors.accentSoft,
            ),
            child: Icon(icon, size: 20, color: AppColors.accent),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.body.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 2),
                Text(
                  sub,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.caption.copyWith(color: Colors.white54),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

/// The last songs played, two to a row on a phone, four on a wide screen.
class _Recent extends StatelessWidget {
  const _Recent();

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: MusicLibrary.history,
    builder: (context, list, _) {
      if (list.isEmpty) return const SizedBox.shrink();
      final tracks = [for (final h in list.take(16)) h.track];
      final cols = MediaQuery.sizeOf(context).width >= 900
          ? 4
          : (MediaQuery.sizeOf(context).width >= 640 ? 3 : 2);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _Heading('Recently played'),
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 0, 8, 18),
            child: LayoutBuilder(
              builder: (context, c) {
                final shown = tracks.take(cols * 2).toList();
                final w = (c.maxWidth - 8 * (cols - 1)) / cols;
                return Wrap(
                  spacing: 8,
                  runSpacing: 2,
                  children: [
                    for (var i = 0; i < shown.length; i++)
                      SizedBox(
                        width: w,
                        child: _RecentTile(
                          track: shown[i],
                          queue: tracks,
                          index: i,
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
        ],
      );
    },
  );
}

class _RecentTile extends StatelessWidget {
  const _RecentTile({
    required this.track,
    required this.queue,
    required this.index,
  });

  final MusicTrack track;
  final List<MusicTrack> queue;
  final int index;

  @override
  Widget build(BuildContext context) {
    // A widget test has no sound card: with no player built yet the tile is
    // simply not "current", which is also true of every tile before playback.
    final player = MusicPlayer.started ? MusicPlayer.instance : null;
    return ListenableBuilder(
      listenable: player ?? const AlwaysStoppedAnimation(0),
      builder: (context, _) {
        final current = player?.current?.id == track.id;
        return MusicTap(
          onTap: () => current
              ? Navigator.of(context).push(MusicNowPlayingScreen.route())
              : playTracks(context, queue, start: index),
          label: track.title,
          child: Container(
            height: 62,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Row(
              children: [
                Stack(
                  children: [
                    Cover(url: track.coverUrl, size: 46, radius: 8),
                    if (current)
                      Positioned.fill(
                        child: Container(
                          decoration: BoxDecoration(
                            color: Colors.black54,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Icon(
                            player?.playing ?? false
                                ? Icons.graphic_eq_rounded
                                : Icons.pause_rounded,
                            size: 20,
                            color: AppColors.accent,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        track.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.body.copyWith(
                          fontWeight: FontWeight.w600,
                          color: current ? AppColors.accent : Colors.white,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        track.artist,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.caption.copyWith(color: Colors.white54),
                      ),
                    ],
                  ),
                ),
                Icon(
                  current && (player?.playing ?? false)
                      ? Icons.pause_rounded
                      : Icons.play_arrow_rounded,
                  size: 26,
                  color: Colors.white70,
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Moods as chips, with the way into the full grid at the end.
class _Moods extends StatelessWidget {
  const _Moods({required this.moods});

  final List<YtMood> moods;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const _Heading('Moods'),
      SizedBox(
        height: 40,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          itemCount: moods.length + 1,
          separatorBuilder: (_, _) => const SizedBox(width: 8),
          itemBuilder: (context, i) {
            if (i == moods.length) {
              return _Chip(
                label: 'All moods & genres',
                icon: Icons.grid_view_rounded,
                onTap: () =>
                    Navigator.of(context).push(MusicExploreScreen.route()),
              );
            }
            final mood = moods[i];
            return _Chip(
              label: mood.title,
              onTap: () => Navigator.of(
                context,
              ).push(MusicShelvesScreen.route(mood)),
            );
          },
        ),
      ),
      const SizedBox(height: 18),
    ],
  );
}

class _Chip extends StatelessWidget {
  const _Chip({required this.label, required this.onTap, this.icon});

  final String label;
  final VoidCallback onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => MusicTap(
    onTap: onTap,
    radius: 14,
    label: label,
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 15),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 15, color: Colors.white54),
            const SizedBox(width: 6),
          ],
          Text(
            label,
            style: AppText.caption.copyWith(
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
        ],
      ),
    ),
  );
}

/// Your playlists, liked songs and the artists you follow.
class _Yours extends StatelessWidget {
  const _Yours();

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: MusicLibrary.changes,
    builder: (context, _) {
      final lists = MusicLibrary.playlists;
      final likes = MusicLibrary.likes;
      final artists = MusicLibrary.artists;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (lists.isNotEmpty || likes.isNotEmpty) ...[
            const _Heading('Your playlists'),
            _Row(
              children: [
                if (likes.isNotEmpty)
                  YtCard(
                    title: 'Liked songs',
                    subtitle: songCount(likes.length),
                    coverUrl: likes.first.track.coverUrl,
                    onTap: () => Navigator.of(
                      context,
                    ).push(MusicLikedScreen.route()),
                  ),
                for (final p in lists)
                  YtCard(
                    title: p.name,
                    subtitle: songCount(p.tracks.length),
                    coverUrl: p.covers.isEmpty ? '' : p.covers.first,
                    onTap: () => Navigator.of(
                      context,
                    ).push(MusicPlaylistScreen.route(p.id)),
                  ),
              ],
            ),
          ],
          if (artists.isNotEmpty) ...[
            const _Heading('Artists you follow'),
            _Row(
              children: [
                for (final a in artists)
                  YtCard(
                    title: a.title,
                    subtitle: a.subtitle,
                    coverUrl: a.thumb ?? '',
                    round: true,
                    width: 120,
                    onTap: () => Navigator.of(context).push(
                      MusicCollectionScreen.fromYt(
                        YtItem(
                          kind: YtKind.artist,
                          id: a.id,
                          title: a.title,
                          thumb: a.thumb,
                          subtitle: a.subtitle,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ],
      );
    },
  );
}

class _Row extends StatelessWidget {
  const _Row({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 224,
    child: ListView.separated(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      itemCount: children.length,
      separatorBuilder: (_, _) => const SizedBox(width: 12),
      itemBuilder: (_, i) => children[i],
    ),
  );
}

/// One YouTube Music home shelf: songs as compact columns, everything else as
/// cards — the same split VyseTV's `YtShelfView` makes.
class _ShelfView extends StatelessWidget {
  const _ShelfView({required this.shelf});

  final YtShelf shelf;

  @override
  Widget build(BuildContext context) {
    final items = shelf.items;
    if (items.isEmpty) return const SizedBox.shrink();
    final allSongs =
        items.every((i) => i.playable) &&
        items.any((i) => i.thumb != null && !i.thumb!.contains('ytimg.com/vi/'));
    if (allSongs && items.length >= 6) {
      return _SongColumns(title: shelf.title, items: items);
    }
    final artists = items.every((i) => i.kind == YtKind.artist);
    final width = artists ? 120.0 : 148.0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _Heading(shelf.title),
        SizedBox(
          height: width + 76,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: items.length,
            separatorBuilder: (_, _) => const SizedBox(width: 12),
            itemBuilder: (_, i) => YtCard(
              title: items[i].title,
              subtitle: items[i].subtitle.isEmpty
                  ? items[i].artistNames
                  : items[i].subtitle,
              coverUrl: items[i].thumb ?? '',
              width: width,
              round: artists,
              onTap: () => _open(context, items, i),
            ),
          ),
        ),
      ],
    );
  }

  void _open(BuildContext context, List<YtItem> items, int i) {
    final item = items[i];
    if (item.playable) {
      playTracks(context, ytTracks(items), start: i);
      return;
    }
    Navigator.of(context).push(MusicCollectionScreen.fromYt(item));
  }
}

/// Songs as four rows to a column, the columns side by side.
class _SongColumns extends StatelessWidget {
  const _SongColumns({required this.title, required this.items});

  final String title;
  final List<YtItem> items;

  static const _perColumn = 4;

  @override
  Widget build(BuildContext context) {
    final tracks = ytTracks(items);
    final columns = (items.length / _perColumn).ceil();
    final width = MediaQuery.sizeOf(context).width * 0.82;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _Heading(title),
        SizedBox(
          height: _perColumn * 60.0,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: columns,
            separatorBuilder: (_, _) => const SizedBox(width: 12),
            itemBuilder: (_, c) {
              final first = c * _perColumn;
              final slice = [
                for (var i = first; i < first + _perColumn && i < tracks.length; i++) i,
              ];
              return SizedBox(
                width: width,
                child: Column(
                  children: [
                    for (final i in slice)
                      Expanded(
                        child: SongRow(
                          track: tracks[i],
                          onTap: () => playTracks(context, tracks, start: i),
                        ),
                      ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
    child: Text(text, style: AppText.headline),
  );
}

class _Trouble extends StatelessWidget {
  const _Trouble({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
    child: Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.wifi_off_rounded, color: Colors.white54),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  "Couldn't reach YouTube Music",
                  style: AppText.body.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Your library still works. Check your connection and try again.',
            style: AppText.caption.copyWith(color: Colors.white54),
          ),
          const SizedBox(height: 10),
          OutlinedButton(onPressed: onRetry, child: const Text('Retry')),
        ],
      ),
    ),
  );
}

class _Skeleton extends StatelessWidget {
  const _Skeleton({required this.rows});

  final int rows;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      for (var r = 0; r < rows; r++) ...[
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
          child: Container(
            width: 140,
            height: 16,
            decoration: BoxDecoration(
              color: AppColors.surface2,
              borderRadius: BorderRadius.circular(6),
            ),
          ),
        ),
        SizedBox(
          height: 200,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: 4,
            separatorBuilder: (_, _) => const SizedBox(width: 12),
            itemBuilder: (_, _) => Container(
              width: 148,
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
        ),
      ],
    ],
  );
}
