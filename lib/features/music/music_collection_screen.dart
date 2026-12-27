import 'package:flutter/material.dart';

import '../../core/music/music_player.dart';
import '../../core/music/music_library.dart';
import '../../core/music/music_service.dart';
import '../../core/music/yt_music.dart';
import '../../core/music/music_track.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../l10n/l10n.dart';
import 'music_focus.dart';
import 'music_now_playing_screen.dart';

/// One album's or one artist's tracks, with a header worth looking at.
///
/// Both arrive from the same search payload as a name and an id, so both need a
/// second request before there is anything to play. They share this screen
/// because the difference is a subtitle and which loader runs, not a layout.
class MusicCollectionScreen extends StatefulWidget {
  const MusicCollectionScreen({
    super.key,
    required this.title,
    required this.subtitle,
    required this.coverUrl,
    required this.load,
  });

  final String title;
  final String subtitle;
  final String coverUrl;

  /// Resolved lazily so the search result can open instantly with the name it
  /// already had, instead of blocking on a fetch that may be slow or absent.
  final Future<List<MusicTrack>> Function() load;

  static Route<void> album(
    MusicAlbum album, {
    Future<MusicAlbumDetails?> Function(String id)? load,
  }) => MaterialPageRoute(
    builder: (_) => MusicCollectionScreen(
      title: album.title,
      subtitle: album.artistName,
      coverUrl: album.coverUrl,
      load: () async {
        final details = await (load ?? MusicService.instance.fetchAlbumDetails)(
          album.id,
        );
        return details?.tracks ?? const [];
      },
    ),
  );

  static Route<void> artist(
    MusicArtist artist, {
    Future<MusicArtistDetails?> Function(String id)? load,
  }) => MaterialPageRoute(
    builder: (_) => MusicCollectionScreen(
      title: artist.name,
      subtitle: '',
      coverUrl: artist.pictureUrl,
      load: () async {
        final details =
            await (load ?? MusicService.instance.fetchArtistDetails)(artist.id);
        return details?.topTracks ?? const [];
      },
    ),
  );

  /// A YouTube Music album, artist or playlist — the same screen, with the
  /// loader the engine already has for that kind.
  static Route<void> fromYt(YtItem item, {YtMusic? yt}) {
    final music = yt ?? YtMusic.instance;
    switch (item.kind) {
      case YtKind.album:
        return MaterialPageRoute(
          builder: (_) => MusicCollectionScreen(
            title: item.title,
            subtitle: item.subtitle,
            coverUrl: item.thumb ?? '',
            load: () async =>
                ytTracks((await music.album(item.id)).tracks),
          ),
        );
      case YtKind.artist:
        return MaterialPageRoute(
          builder: (_) => MusicCollectionScreen(
            title: item.title,
            subtitle: item.subtitle,
            coverUrl: item.thumb ?? '',
            load: () async =>
                ytTracks((await music.artist(item.id)).songs),
          ),
        );
      case YtKind.playlist:
        return MaterialPageRoute(
          builder: (_) => MusicCollectionScreen(
            title: item.title,
            subtitle: item.subtitle,
            coverUrl: item.thumb ?? '',
            load: () async =>
                ytTracks((await music.wholePlaylist(item.id)).tracks),
          ),
        );
      case YtKind.song:
      case YtKind.video:
      case YtKind.unknown:
        return MaterialPageRoute(
          builder: (_) => MusicCollectionScreen(
            title: item.title,
            subtitle: item.subtitle,
            coverUrl: item.thumb ?? '',
            load: () async => ytTracks([item]),
          ),
        );
    }
  }

  @override
  State<MusicCollectionScreen> createState() => _MusicCollectionScreenState();
}

class _MusicCollectionScreenState extends State<MusicCollectionScreen> {
  List<MusicTrack>? _tracks;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    List<MusicTrack> tracks;
    try {
      tracks = await widget.load();
    } catch (_) {
      tracks = const [];
    }
    if (!mounted) return;
    setState(() => _tracks = tracks);
  }

  @override
  Widget build(BuildContext context) {
    final tracks = _tracks;
    return Scaffold(
      backgroundColor: AppColors.defaultBg,
      appBar: AppBar(
        backgroundColor: AppColors.defaultBg,
        title: Text(widget.title, style: AppText.title),
      ),
      body: tracks == null
          ? const Center(child: CircularProgressIndicator())
          : tracks.isEmpty
          ? Center(child: Text(context.l10n.noResults, style: AppText.caption))
          : ListView.builder(
              itemCount: tracks.length + 1,
              itemBuilder: (context, i) {
                if (i == 0) {
                  return ListTile(
                    leading: widget.coverUrl.isEmpty
                        ? const Icon(Icons.album_rounded)
                        : Image.network(
                            widget.coverUrl,
                            width: 56,
                            height: 56,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) =>
                                const Icon(Icons.album_rounded),
                          ),
                    title: Text(widget.subtitle, style: AppText.caption),
                  );
                }
                final track = tracks[i - 1];
                return MusicTap(
                  onTap: () async {
                    await MusicPlayer.instance.playQueue(tracks, start: i - 1);
                    if (!mounted) return;
                    await Navigator.of(
                      context,
                    ).push(MusicNowPlayingScreen.route());
                  },
                  label: track.title,
                  radius: 12,
                  child: ListTile(
                    title: Text(track.title, style: AppText.body),
                    trailing: Text(
                      _duration(track.durationSeconds),
                      style: AppText.caption,
                    ),
                    onTap: () =>
                        MusicPlayer.instance.playQueue(tracks, start: i - 1),
                  ),
                );
              },
            ),
    );
  }

  static String _duration(int seconds) {
    final m = seconds ~/ 60;
    final s = seconds % 60;
    return '$m:${s.toString().padLeft(2, '0')}';
  }
}
