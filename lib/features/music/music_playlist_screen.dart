import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../core/music/music_downloads.dart';
import '../../core/music/music_library.dart';
import '../../core/music/music_player.dart';
import '../../core/music/music_track.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../core/ui/app_dialog.dart';
import '../../l10n/l10n.dart';
import 'music_downloads_screen.dart';
import 'music_focus.dart';
import 'music_now_playing_screen.dart';

/// One of your playlists, editable: rename, delete, reorder, drop a song, or
/// send the whole thing to the offline queue.
///
/// The order is written on every drop — [MusicLibrary.reorderPlaylist] — not
/// kept in widget state, so leaving mid-drag cannot lose a move.
class MusicPlaylistScreen extends StatefulWidget {
  const MusicPlaylistScreen({super.key, required this.playlistId});

  final String playlistId;

  static Route<void> route(String id) =>
      MaterialPageRoute(builder: (_) => MusicPlaylistScreen(playlistId: id));

  @override
  State<MusicPlaylistScreen> createState() => _MusicPlaylistScreenState();
}

class _MusicPlaylistScreenState extends State<MusicPlaylistScreen> {
  Future<void> _rename(BuildContext context, MyPlaylist playlist) async {
    final controller = TextEditingController(text: playlist.name);
    final name = await AppDialog.show<String>(
      context,
      title: context.l10n.rename,
      body: TextField(
        controller: controller,
        autofocus: true,
        textInputAction: TextInputAction.done,
        onSubmitted: (v) => Navigator.of(context, rootNavigator: true).pop(v),
      ),
      actions: [
        TvAlertAction(
          label: context.l10n.cancel,
          autofocus: false,
          onTap: () => Navigator.of(context, rootNavigator: true).pop(),
        ),
        TvAlertAction(
          label: context.l10n.save,
          primary: true,
          onTap: () => Navigator.of(
            context,
            rootNavigator: true,
          ).pop(controller.text),
        ),
      ],
    );
    controller.dispose();
    if (name == null || name.trim().isEmpty) return;
    MusicLibrary.savePlaylist(playlist.copyWith(name: name.trim()));
  }

  Future<void> _delete(BuildContext context, MyPlaylist playlist) async {
    final ok = await AppDialog.confirm(
      context,
      title: context.l10n.delete,
      message: playlist.name,
      confirmLabel: context.l10n.delete,
      destructive: true,
    );
    if (!ok) return;
    MusicLibrary.deletePlaylist(playlist.id);
    if (context.mounted) Navigator.of(context).pop();
  }

  Future<void> _play(List<MusicTrack> tracks, int index) async {
    await MusicPlayer.instance.playQueue(tracks, start: index);
    if (!mounted) return;
    await Navigator.of(context).push(MusicNowPlayingScreen.route());
  }

  Future<void> _download(List<MusicTrack> tracks) async {
    final queued = await MusicDownloads.downloadTracks(tracks);
    if (!mounted) return;
    if (queued > 0) {
      await Navigator.of(context).push(MusicDownloadsScreen.route());
    } else {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(context.l10n.downloads)));
    }
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder(
      valueListenable: MusicLibrary.playlistsListenable,
      builder: (context, _, _) {
        final playlist = MusicLibrary.playlist(widget.playlistId);
        if (playlist == null) {
          return Scaffold(
            backgroundColor: AppColors.defaultBg,
            appBar: AppBar(backgroundColor: AppColors.defaultBg),
            body: const SizedBox.shrink(),
          );
        }
        final tracks = playlist.tracks;
        return Scaffold(
          backgroundColor: AppColors.defaultBg,
          appBar: AppBar(
            backgroundColor: AppColors.defaultBg,
            title: Text(playlist.name, style: AppText.title),
            actions: [
              IconButton(
                tooltip: context.l10n.download,
                icon: const Icon(Icons.download_rounded),
                onPressed: tracks.isEmpty ? null : () => _download(tracks),
              ),
              IconButton(
                tooltip: context.l10n.rename,
                icon: const Icon(Icons.edit_outlined),
                onPressed: () => _rename(context, playlist),
              ),
              IconButton(
                tooltip: context.l10n.delete,
                icon: const Icon(Icons.delete_outline_rounded),
                onPressed: () => _delete(context, playlist),
              ),
            ],
          ),
          body: tracks.isEmpty
              ? Center(
                  child: Text(
                    context.l10n.musicPlaylistEmpty,
                    style: AppText.caption,
                  ),
                )
              : ReorderableListView.builder(
                  header: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                    child: Row(
                      children: [
                        Text('${tracks.length}', style: AppText.caption),
                        const Spacer(),
                        TextButton.icon(
                          onPressed: () => _play(tracks, 0),
                          icon: const Icon(Icons.play_arrow_rounded),
                          label: Text(context.l10n.play),
                        ),
                      ],
                    ),
                  ),
                  itemCount: tracks.length,
                  onReorderItem: (from, to) =>
                      MusicLibrary.reorderPlaylist(playlist.id, from, to),
                  itemBuilder: (context, i) {
                    final t = tracks[i];
                    return MusicTap(
                      key: ValueKey('${playlist.id}:${t.id}'),
                      onTap: () => _play(tracks, i),
                      label: t.title,
                      child: ListTile(
                        leading: _Cover(track: t),
                        title: Text(
                          t.title,
                          style: AppText.body,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: Text(
                          t.artist,
                          style: AppText.caption,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        trailing: IconButton(
                          tooltip: context.l10n.remove,
                          icon: const Icon(Icons.close_rounded),
                          onPressed: () =>
                              MusicLibrary.removeFromPlaylist(playlist.id, i),
                        ),
                      ),
                    );
                  },
                ),
        );
      },
    );
  }
}

class _Cover extends StatelessWidget {
  const _Cover({required this.track});

  final MusicTrack track;

  @override
  Widget build(BuildContext context) {
    const size = 44.0;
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
