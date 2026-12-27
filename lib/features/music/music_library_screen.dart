import 'package:flutter/material.dart';

import '../../core/music/music_library.dart';
import '../../core/music/music_player.dart';
import '../../core/music/music_track.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../l10n/l10n.dart';
import 'music_focus.dart';
import 'music_now_playing_screen.dart';
import 'music_playlist_import_screen.dart';
import 'music_playlist_screen.dart';

/// What the app already knows you like: the songs you starred, the playlists you
/// made, and what you heard last.
///
/// All three have been written to disk on every like and every play since the
/// port; nothing ever read them back.
class MusicLibraryScreen extends StatelessWidget {
  const MusicLibraryScreen({
    super.key,
    this.likes,
    this.playlists,
    this.recent,
  });

  final List<LikedSong>? likes;
  final List<MyPlaylist>? playlists;
  final List<LikedSong>? recent;

  static Route<void> route() =>
      MaterialPageRoute(builder: (_) => const MusicLibraryScreen());

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.defaultBg,
      appBar: AppBar(
        backgroundColor: AppColors.defaultBg,
        title: Text(context.l10n.favourites, style: AppText.title),
        actions: [
          IconButton(
            tooltip: context.l10n.musicImportPlaylist,
            icon: const Icon(Icons.playlist_add_rounded),
            onPressed: () =>
                Navigator.of(context).push(MusicPlaylistImportScreen.route()),
          ),
        ],
      ),
      body: ListenableBuilder(
        listenable: MusicLibrary.changes,
        builder: (context, _) {
          final starred = likes ?? MusicLibrary.likes;
          final made = playlists ?? MusicLibrary.playlists;
          final heard = recent ?? MusicLibrary.history.value;
          if (starred.isEmpty && made.isEmpty && heard.isEmpty) {
            return Center(
              child: Text(context.l10n.noSongsFound, style: AppText.caption),
            );
          }
          return ListView(
            children: [
              if (made.isNotEmpty) ...[
                _Heading(text: context.l10n.livePlaylists),
                for (final list in made)
                  MusicTap(
                    onTap: () => _play(context, list.tracks),
                    label: list.name,
                    radius: 12,
                    child: ListTile(
                      leading: const Icon(Icons.queue_music_rounded),
                      title: Text(list.name, style: AppText.body),
                      subtitle: Text(
                        '${list.tracks.length}',
                        style: AppText.caption,
                      ),
                      trailing: IconButton(
                        tooltip: context.l10n.rename,
                        icon: const Icon(Icons.edit_outlined, size: 20),
                        onPressed: () => Navigator.of(
                          context,
                        ).push(MusicPlaylistScreen.route(list.id)),
                      ),
                    ),
                  ),
              ],
              if (starred.isNotEmpty) ...[
                _Heading(text: context.l10n.favourites),
                for (final song in starred) _SongRow(song.track, starred),
              ],
              if (heard.isNotEmpty) ...[
                _Heading(text: context.l10n.history),
                for (final song in heard.take(20))
                  _SongRow(song.track, starred),
              ],
            ],
          );
        },
      ),
    );
  }

  Future<void> _play(BuildContext context, List<MusicTrack> tracks) async {
    if (tracks.isEmpty) return;
    await MusicPlayer.instance.playQueue(tracks);
    if (!context.mounted) return;
    await Navigator.of(context).push(MusicNowPlayingScreen.route());
  }
}

class _Heading extends StatelessWidget {
  const _Heading({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 18, 16, 6),
    child: Text(text, style: AppText.title.copyWith(fontSize: 14)),
  );
}

class _SongRow extends StatelessWidget {
  const _SongRow(this.track, this.queue);
  final MusicTrack track;
  final List<LikedSong> queue;

  @override
  Widget build(BuildContext context) => MusicTap(
    onTap: () async {
      final tracks = [for (final s in queue) s.track];
      final at = tracks.indexWhere((t) => t.id == track.id);
      await MusicPlayer.instance.playQueue(tracks, start: at < 0 ? 0 : at);
      if (!context.mounted) return;
      await Navigator.of(context).push(MusicNowPlayingScreen.route());
    },
    label: '${track.title} — ${track.artist}',
    radius: 12,
    child: ListTile(
      leading: const Icon(Icons.music_note_rounded),
      title: Text(track.title, style: AppText.body),
      subtitle: Text(track.artist, style: AppText.caption),
      trailing: IconButton(
        icon: Icon(
          MusicLibrary.isLiked(track.id)
              ? Icons.favorite_rounded
              : Icons.favorite_border_rounded,
          size: 20,
        ),
        onPressed: () => MusicLibrary.toggleLike(track),
      ),
    ),
  );
}
