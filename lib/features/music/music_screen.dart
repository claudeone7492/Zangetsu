import 'package:flutter/material.dart';

import '../../core/music/music_player.dart';
import '../../core/music/music_service.dart';
import '../../core/music/music_track.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../l10n/l10n.dart';
import 'music_downloads_screen.dart';
import 'music_explore_screen.dart';
import 'music_focus.dart';
import 'music_library_screen.dart';
import 'music_now_playing_screen.dart';
import 'music_artist_screen.dart';
import 'music_collection_screen.dart';

/// Browse the music the engine already knows how to play.
///
/// The engine (search, library, downloads, queue, party sync) has been in the
/// tree with no screen in front of it, so none of it was reachable from
/// anywhere a viewer could go. This is the thinnest surface that makes it real:
/// one search field, the tracks it returns, and a tap that starts a queue.
/// Albums, artists, lyrics and offline downloads are engine features waiting for
/// their own screens, not for this one to grow.
class MusicScreen extends StatefulWidget {
  const MusicScreen({super.key, this.search});

  /// Injected so a test can answer without a network, and so the screen never
  /// reaches into a singleton it does not own.
  final Future<MusicSearchData> Function(String query)? search;

  static Route<void> route() =>
      MaterialPageRoute(builder: (_) => const MusicScreen());

  @override
  State<MusicScreen> createState() => _MusicScreenState();
}

class _MusicScreenState extends State<MusicScreen> {
  final _query = TextEditingController();

  MusicSearchData? _data;
  bool _busy = false;
  bool _asked = false;

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  Future<void> _run() async {
    final term = _query.text.trim();
    if (term.isEmpty) return;
    setState(() {
      _busy = true;
      _asked = true;
    });
    final search = widget.search ?? MusicService.instance.searchFull;
    MusicSearchData data;
    try {
      data = await search(term);
    } catch (_) {
      // A search that throws is, from here, a search that found nothing.
      data = MusicSearchData.empty;
    }
    if (!mounted) return;
    setState(() {
      _data = data;
      _busy = false;
    });
  }

  /// A term can match an album or an artist and no individual track, and saying
  /// "no results" over a screen full of album sleeves would be a lie.
  bool get _nothingFound {
    final data = _data;
    if (data == null) return false;
    return data.tracks.isEmpty &&
        data.albums.isEmpty &&
        data.artists.isEmpty &&
        data.playlists.isEmpty;
  }

  Future<void> _play(int index) async {
    await MusicPlayer.instance.playQueue(_data!.tracks, start: index);
    if (!mounted) return;
    await Navigator.of(context).push(MusicNowPlayingScreen.route());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.defaultBg,
      appBar: AppBar(
        backgroundColor: AppColors.defaultBg,
        title: Row(
          children: [
            const Icon(Icons.music_note_rounded, size: 20),
            const SizedBox(width: 8),
            Text(context.l10n.music, style: AppText.title),
          ],
        ),
        actions: [
          IconButton(
            tooltip: context.l10n.favourites,
            icon: const Icon(Icons.favorite_border_rounded),
            onPressed: () =>
                Navigator.of(context).push(MusicLibraryScreen.route()),
          ),
          IconButton(
            tooltip: context.l10n.musicExplore,
            icon: const Icon(Icons.explore_rounded),
            onPressed: () =>
                Navigator.of(context).push(MusicExploreScreen.route()),
          ),
          IconButton(
            tooltip: context.l10n.downloads,
            icon: const Icon(Icons.download_done_rounded),
            onPressed: () =>
                Navigator.of(context).push(MusicDownloadsScreen.route()),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: TextField(
              controller: _query,
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => _run(),
              style: AppText.body,
              decoration: InputDecoration(
                hintText: context.l10n.searchSongs,
                prefixIcon: const Icon(Icons.search_rounded, size: 20),
              ),
            ),
          ),
          if (_busy)
            const Padding(
              padding: EdgeInsets.all(24),
              child: CircularProgressIndicator(),
            )
          else if (_asked && _nothingFound)
            Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                context.l10n.noSongsFound,
                style: AppText.caption,
                textAlign: TextAlign.center,
              ),
            )
          else if (_data != null && _data!.albums.isNotEmpty)
            _Strip(
              label: context.l10n.albums,
              children: [
                for (final album in _data!.albums)
                  _Card(
                    imageUrl: album.coverUrl,
                    title: album.title,
                    subtitle: album.artistName,
                    onTap: () => Navigator.push(
                      context,
                      MusicCollectionScreen.album(album),
                    ),
                  ),
              ],
            ),
          if (_data != null && _data!.artists.isNotEmpty)
            _Strip(
              label: context.l10n.artists,
              children: [
                for (final artist in _data!.artists)
                  _Card(
                    imageUrl: artist.pictureUrl,
                    title: artist.name,
                    subtitle: '',
                    round: true,
                    onTap: () => Navigator.push(
                      context,
                      MusicArtistScreen.route(artist),
                    ),
                  ),
              ],
            ),
          Expanded(
            child: ListView.builder(
              itemCount: (_data?.tracks.length ?? 0) + 0,
              itemBuilder: (context, i) {
                final track = _data!.tracks[i];
                return MusicTap(
                  onTap: () => _play(i),
                  label: '${track.title} — ${track.artist}',
                  radius: 12,
                  child: ListTile(
                    leading: track.coverUrl.isEmpty
                        ? const Icon(Icons.music_note_rounded)
                        : Image.network(
                            track.coverUrl,
                            width: 44,
                            height: 44,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) =>
                                const Icon(Icons.music_note_rounded),
                          ),
                    title: Text(track.title, style: AppText.body),
                    subtitle: Text(track.artist, style: AppText.caption),
                    trailing: Text(
                      _duration(track.durationSeconds),
                      style: AppText.caption,
                    ),
                    onTap: () => _play(i),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  static String _duration(int seconds) {
    final m = seconds ~/ 60;
    final s = seconds % 60;
    return '$m:${s.toString().padLeft(2, '0')}';
  }
}

/// A horizontal run of covers under its own heading.
class _Strip extends StatelessWidget {
  const _Strip({required this.label, required this.children});
  final String label;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
        child: Text(label, style: AppText.title.copyWith(fontSize: 14)),
      ),
      SizedBox(
        height: 132,
        child: ListView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          children: children,
        ),
      ),
    ],
  );
}

class _Card extends StatelessWidget {
  const _Card({
    required this.imageUrl,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.round = false,
  });

  final String imageUrl;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final bool round;

  @override
  Widget build(BuildContext context) => MusicTap(
    onTap: onTap,
    label: title,
    radius: round ? 44 : 6,
    child: Container(
      width: 92,
      margin: const EdgeInsets.only(right: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(round ? 44 : 6),
            child: imageUrl.isEmpty
                ? const SizedBox(
                    width: 84,
                    height: 84,
                    child: Icon(Icons.music_note_rounded),
                  )
                : Image.network(
                    imageUrl,
                    width: 84,
                    height: 84,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => const SizedBox(
                      width: 84,
                      height: 84,
                      child: Icon(Icons.music_note_rounded),
                    ),
                  ),
          ),
          const SizedBox(height: 6),
          Text(
            title,
            style: AppText.caption,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          if (subtitle.isNotEmpty)
            Text(
              subtitle,
              style: AppText.caption,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
        ],
      ),
    ),
  );
}
