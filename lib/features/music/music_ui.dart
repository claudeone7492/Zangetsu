import 'package:flutter/material.dart';

import '../../core/music/music_library.dart';
import '../../core/music/music_player.dart';
import '../../core/music/music_track.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../l10n/l10n.dart';
import 'music_focus.dart';
import 'music_now_playing_screen.dart';

/// The pieces every music surface is built from.
///
/// VyseTV keeps these in `screens/music/music_ui.dart` plus
/// `widgets/music_widgets.dart`; the port had the screens and none of the
/// components, so each screen grew its own sleeve, its own heart and its own
/// way of starting a queue. One home for them means a like looks like a like
/// everywhere, and a new page costs a list and a shelf instead of a rewrite.

/// Starts [tracks] at [start] and opens the player, the way every row and tile
/// in the app does it.
Future<void> playTracks(
  BuildContext context,
  List<MusicTrack> tracks, {
  int start = 0,
  bool shuffled = false,
}) async {
  if (tracks.isEmpty) return;
  await MusicPlayer.instance.playQueue(tracks, start: start, shuffled: shuffled);
  if (context.mounted) {
    await Navigator.of(context).push(MusicNowPlayingScreen.route());
  }
}

/// A square cover with rounded corners, the one shape used for albums,
/// playlists, artists and liked-songs art.
class Cover extends StatelessWidget {
  const Cover({
    super.key,
    required this.url,
    this.size = 56,
    this.radius = 10,
    this.icon,
    this.tint,
  });

  final String url;
  final double size;
  final double radius;
  final IconData? icon;
  final Color? tint;

  @override
  Widget build(BuildContext context) {
    final fallback = Container(
      width: size,
      height: size,
      color: tint ?? AppColors.surface2,
      child: Icon(icon ?? Icons.music_note, size: size * 0.4, color: Colors.white54),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: url.isEmpty
          ? fallback
          : Image.network(
              url,
              width: size,
              height: size,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => fallback,
            ),
    );
  }
}

/// The heart. Optimistic on purpose: the store is local, so a like that is
/// refused cannot leave the icon disagreeing with the list.
class LikeButton extends StatelessWidget {
  const LikeButton({super.key, required this.track, this.size = 22});

  final MusicTrack track;
  final double size;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: MusicLibrary.likesListenable,
      builder: (context, _) {
        final liked = MusicLibrary.isLiked(track.id);
        return MusicTap(
          onTap: () => MusicLibrary.setLiked(track, !liked),
          child: Icon(
            liked ? Icons.favorite_rounded : Icons.favorite_border_rounded,
            size: size,
            color: liked ? AppColors.accent : Colors.white70,
            semanticLabel: liked ? 'Unlike' : 'Like',
          ),
        );
      },
    );
  }
}

/// A row of songs: number or cover, title, artist, length, like. The one list
/// shape used by albums, playlists, liked songs, history and search results.
class SongRow extends StatelessWidget {
  const SongRow({
    super.key,
    required this.track,
    this.number,
    this.onTap,
    this.trailing,
    this.showLike = true,
    this.subtitle,
  });

  final MusicTrack track;
  final int? number;
  final VoidCallback? onTap;
  final Widget? trailing;
  final bool showLike;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final player = MusicPlayer.started ? MusicPlayer.instance : null;
    final isCurrent = player?.current?.id == track.id;
    return MusicTap(
      onTap: onTap ?? () {},
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
        decoration: BoxDecoration(
          color: isCurrent ? AppColors.accentSoft : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          children: [
            if (number != null)
              SizedBox(
                width: 28,
                child: Text(
                  '$number',
                  textAlign: TextAlign.center,
                  style: AppText.caption.copyWith(
                    color: isCurrent ? AppColors.accent : Colors.white54,
                  ),
                ),
              )
            else
              Cover(url: track.coverUrl, size: 44),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    track.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.body.copyWith(
                      color: isCurrent ? AppColors.accent : Colors.white,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle ?? track.artist,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.caption.copyWith(color: Colors.white60),
                  ),
                ],
              ),
            ),
            if (track.durationSeconds > 0)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Text(
                  clockOf(track.durationSeconds),
                  style: AppText.caption.copyWith(color: Colors.white54),
                ),
              ),
            ?trailing,
            if (showLike) LikeButton(track: track),
          ],
        ),
      ),
    );
  }
}

/// A card for one album, playlist or YouTube item: art, title, one line under.
class YtCard extends StatelessWidget {
  const YtCard({
    super.key,
    required this.title,
    required this.coverUrl,
    this.subtitle,
    this.onTap,
    this.width = 148,
    this.round = false,
  });

  final String title;
  final String coverUrl;
  final String? subtitle;
  final VoidCallback? onTap;
  final double width;
  final bool round;

  @override
  Widget build(BuildContext context) {
    final size = width;
    return MusicTap(
      onTap: onTap ?? () {},
      child: SizedBox(
        width: width,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(round ? size / 2 : 12),
              child: Cover(url: coverUrl, size: size, radius: round ? size / 2 : 12),
            ),
            const SizedBox(height: 8),
            Text(
              title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppText.body.copyWith(fontWeight: FontWeight.w600),
            ),
            if (subtitle != null && subtitle!.isNotEmpty) ...[
              const SizedBox(height: 2),
              Text(
                subtitle!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppText.caption.copyWith(color: Colors.white54),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// A horizontal shelf: a heading with an optional "see all", then its tiles.
class Shelf extends StatelessWidget {
  const Shelf({
    super.key,
    required this.title,
    required this.children,
    this.onSeeAll,
    this.height = 208,
  });

  final String title;
  final List<Widget> children;
  final VoidCallback? onSeeAll;
  final double height;

  @override
  Widget build(BuildContext context) {
    if (children.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 18, 8, 8),
          child: Row(
            children: [
              Expanded(child: Text(title, style: AppText.headline)),
              if (onSeeAll != null)
                TextButton(
                  onPressed: onSeeAll,
                  child: Text(
                    'See all',
                    style: AppText.caption.copyWith(color: AppColors.accent),
                  ),
                ),
            ],
          ),
        ),
        SizedBox(
          height: height,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: children.length,
            separatorBuilder: (_, _) => const SizedBox(width: 12),
            itemBuilder: (_, i) => children[i],
          ),
        ),
      ],
    );
  }
}

/// The playlist picker behind "add to playlist", plus the editor that creates
/// one on the spot — VyseTV's `showAddToPlaylist` and `showPlaylistEditor`.
Future<bool> showAddToPlaylist(
  BuildContext context,
  List<MusicTrack> tracks,
) async {
  if (tracks.isEmpty) return false;
  final added = await showModalBottomSheet<String>(
    context: context,
    backgroundColor: AppColors.surface,
    isScrollControlled: true,
    builder: (sheet) => SafeArea(
      child: ListenableBuilder(
        listenable: MusicLibrary.playlistsListenable,
        builder: (context, _) {
          final lists = MusicLibrary.playlists;
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 18, 12, 6),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        tracks.length == 1
                            ? 'Add "${tracks.first.title}" to…'
                            : 'Add ${tracks.length} songs to…',
                        style: AppText.title,
                        maxLines: 2,
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(sheet).pop(),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
              ),
              ListTile(
                leading: const Icon(Icons.add_rounded),
                title: const Text('New playlist'),
                onTap: () async {
                  final name = await showPlaylistEditor(context, tracks: tracks);
                  if (name != null && sheet.mounted) {
                    Navigator.of(sheet).pop(name);
                  }
                },
              ),
              if (lists.isEmpty)
                const Padding(
                  padding: EdgeInsets.fromLTRB(20, 8, 20, 24),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'No playlists yet.',
                      style: TextStyle(color: Colors.white54),
                    ),
                  ),
                )
              else
                Flexible(
                  child: ListView(
                    shrinkWrap: true,
                    children: [
                      for (final p in lists)
                        ListTile(
                          leading: PlaylistArt(playlist: p, size: 40),
                          title: Text(p.name),
                          subtitle: Text('${p.tracks.length} songs'),
                          onTap: () {
                            MusicLibrary.addToPlaylist(p.id, tracks);
                            Navigator.of(sheet).pop(p.id);
                          },
                        ),
                    ],
                  ),
                ),
              const SizedBox(height: 8),
            ],
          );
        },
      ),
    ),
  );
  if (added != null && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Added to playlist')),
    );
  }
  return added != null;
}

/// Names a playlist, or renames one. Returns the name, or null when dismissed.
Future<String?> showPlaylistEditor(
  BuildContext context, {
  MyPlaylist? existing,
  List<MusicTrack> tracks = const [],
}) async {
  final controller = TextEditingController(text: existing?.name ?? '');
  final name = await showDialog<String>(
    context: context,
    builder: (dialog) => AlertDialog(
      backgroundColor: AppColors.surface,
      title: Text(existing == null ? 'New playlist' : 'Rename playlist'),
      content: TextField(
        controller: controller,
        autofocus: true,
        decoration: const InputDecoration(hintText: 'Playlist name'),
        onSubmitted: (v) => Navigator.of(dialog).pop(v.trim()),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialog).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(dialog).pop(controller.text.trim()),
          child: const Text('Save'),
        ),
      ],
    ),
  );
  controller.dispose();
  if (name == null || name.isEmpty) return null;
  if (existing == null) {
    final id = MusicLibrary.createPlaylist(name, tracks: tracks);
    return id;
  }
  MusicLibrary.savePlaylist(existing.copyWith(name: name));
  return name;
}

/// Four album sleeves in a 2×2 grid, or a note when there is nothing to show —
/// the art a playlist or the liked list wears when it has no cover of its own.
class PlaylistArt extends StatelessWidget {
  const PlaylistArt({super.key, required this.playlist, this.size = 56});

  final MyPlaylist playlist;
  final double size;

  @override
  Widget build(BuildContext context) => _QuadArt(
    covers: playlist.covers,
    size: size,
    icon: Icons.queue_music_rounded,
  );
}

class LikedArt extends StatelessWidget {
  const LikedArt({super.key, this.size = 56});

  final double size;

  @override
  Widget build(BuildContext context) => _QuadArt(
    covers: MusicLibrary.likes.take(4).map((l) => l.track.coverUrl).toList(),
    size: size,
    icon: Icons.favorite_rounded,
    tint: AppColors.accent,
  );
}

class _QuadArt extends StatelessWidget {
  const _QuadArt({
    required this.covers,
    required this.size,
    required this.icon,
    this.tint,
  });

  final List<String> covers;
  final double size;
  final IconData icon;
  final Color? tint;

  @override
  Widget build(BuildContext context) {
    final shown = covers.where((c) => c.isNotEmpty).take(4).toList();
    if (shown.isEmpty) {
      return Cover(url: '', size: size, icon: icon, tint: tint);
    }
    if (shown.length == 1) return Cover(url: shown.first, size: size);
    final half = size / 2;
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: SizedBox(
        width: size,
        height: size,
        child: Column(
          children: [
            for (var row = 0; row < 2; row++)
              SizedBox(
                height: half,
                child: Row(
                  children: [
                    for (var col = 0; col < 2; col++)
                      SizedBox(
                        width: half,
                        height: half,
                        child: Cover(
                          url: shown.length > row * 2 + col
                              ? shown[row * 2 + col]
                              : '',
                          size: half,
                          radius: 0,
                        ),
                      ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// m:ss (or h:mm:ss), the length shown on a row — VyseTV's format, which
/// drops the leading zero on minutes.
String clockOf(int seconds) {
  if (seconds <= 0) return '';
  final h = seconds ~/ 3600;
  final m = (seconds % 3600) ~/ 60;
  final s = (seconds % 60).toString().padLeft(2, '0');
  return h > 0 ? '$h:${m.toString().padLeft(2, '0')}:$s' : '$m:$s';
}

/// "3 songs · 12 min", the line under a collection title.
String songCount(int n) => '$n ${n == 1 ? 'song' : 'songs'}';

String totalTime(int seconds) {
  if (seconds <= 0) return '';
  final h = seconds ~/ 3600;
  final m = (seconds % 3600) ~/ 60;
  if (h > 0) return '${h}h ${m}m';
  return '${m}m';
}

/// The header a collection page wears: big art, title, meta line, actions.
class MusicHero extends StatelessWidget {
  const MusicHero({
    super.key,
    required this.title,
    required this.coverUrl,
    this.subtitle,
    this.meta,
    this.actions = const [],
    this.round = false,
  });

  final String title;
  final String coverUrl;
  final String? subtitle;
  final String? meta;
  final List<Widget> actions;
  final bool round;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Cover(url: coverUrl, size: 132, radius: round ? 66 : 14),
          const SizedBox(width: 18),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                Text(
                  title,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.largeTitle,
                ),
                if (subtitle != null && subtitle!.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    subtitle!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.body.copyWith(color: Colors.white70),
                  ),
                ],
                if (meta != null && meta!.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    meta!,
                    style: AppText.caption.copyWith(color: Colors.white54),
                  ),
                ],
                if (actions.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  Wrap(spacing: 10, runSpacing: 10, children: actions),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Play and Shuffle for a collection, the two buttons every page opens with.
List<Widget> collectionActions(
  BuildContext context,
  List<MusicTrack> tracks, {
  bool shuffle = true,
}) => [
  FilledButton.icon(
    onPressed: tracks.isEmpty
        ? null
        : () => playTracks(context, tracks, start: 0),
    icon: const Icon(Icons.play_arrow_rounded),
    label: Text(context.l10n.play),
  ),
  if (shuffle)
    OutlinedButton.icon(
      onPressed: tracks.isEmpty
          ? null
          : () => playTracks(context, tracks, shuffled: true),
      icon: const Icon(Icons.shuffle_rounded),
      label: Text(context.l10n.shuffle),
    ),
];

class EmptyNote extends StatelessWidget {
  const EmptyNote({
    super.key,
    required this.icon,
    required this.title,
    required this.body,
  });

  final IconData icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 44, color: Colors.white38),
          const SizedBox(height: 14),
          Text(title, style: AppText.title, textAlign: TextAlign.center),
          const SizedBox(height: 6),
          Text(
            body,
            style: AppText.caption.copyWith(color: Colors.white54),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    ),
  );
}
