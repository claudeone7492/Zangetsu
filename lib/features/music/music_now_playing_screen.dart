import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../core/music/music_player.dart';
import '../../core/music/music_track.dart';
import '../../core/music/yt_music.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../l10n/l10n.dart';
import 'music_artist_screen.dart';
import 'music_collection_screen.dart';
import 'music_focus.dart';
import 'music_now_playing_view.dart';
import 'music_party.dart';
import 'music_party_sheet.dart';
import 'music_ui.dart';

/// The screen behind a playing song, laid out the way VyseTV's player page is:
/// the sleeve blurred behind everything, the sleeve again, the title, the like
/// and the playlist button, a seek bar, the transport with shuffle and repeat,
/// a volume slider, then the words and the queue underneath.
///
/// Tapping a track used to start it and give you nothing back — no pause, no
/// skip, no way to know what was playing. The engine had all of it; this is the
/// surface that spends it.
class MusicNowPlayingScreen extends StatefulWidget {
  const MusicNowPlayingScreen({super.key, this.lyrics, this.view});

  /// Injected so a test can answer without the lyrics service.
  final Future<LyricsData> Function(MusicTrack track)? lyrics;

  /// Injected because the app's player builds native libraries on construction.
  final MusicNowPlayingView? view;

  static Route<void> route() =>
      MaterialPageRoute(builder: (_) => const MusicNowPlayingScreen());

  @override
  State<MusicNowPlayingScreen> createState() => _MusicNowPlayingScreenState();
}

class _MusicNowPlayingScreenState extends State<MusicNowPlayingScreen> {
  Future<LyricsData>? _words;
  String? _forTrack;

  late final MusicNowPlayingView _player = widget.view ?? PlayerMusicView();

  @override
  void initState() {
    super.initState();
    _player.addListener(_changed);
    _askForWords();
  }

  @override
  void dispose() {
    _player.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    if (!mounted) return;
    _askForWords();
    setState(() {});
  }

  /// Lyrics belong to the track, not to the screen, so they are fetched again
  /// only when the track changes — not on every position tick.
  void _askForWords() {
    final track = _player.current;
    if (track == null || track.id == _forTrack) return;
    _forTrack = track.id;
    _words = (widget.lyrics ?? _player.lyricsFor)(track);
  }

  @override
  Widget build(BuildContext context) {
    final track = _player.current;
    return Scaffold(
      backgroundColor: AppColors.bg,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.keyboard_arrow_down_rounded),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        title: Text(context.l10n.music, style: AppText.caption),
        actions: [
          // A listening room works from this screen, and shows on the bar while
          // one is open, so the way out is never behind the way in.
          ListenableBuilder(
            listenable: MusicParty.instance,
            builder: (context, _) {
              final inRoom = MusicParty.instance.active;
              return IconButton(
                tooltip: 'Listen together',
                icon: Icon(
                  Icons.groups_rounded,
                  color: inRoom ? AppColors.accent : null,
                ),
                onPressed: () => showMusicPartySheet(context),
              );
            },
          ),
        ],
      ),
      body: track == null
          ? Center(
              child: Text(context.l10n.noSongsFound, style: AppText.caption),
            )
          : Stack(
              children: [
                Positioned.fill(child: _Backdrop(url: track.coverUrl)),
                ListView(
                  padding: EdgeInsets.fromLTRB(
                    24,
                    kToolbarHeight + MediaQuery.paddingOf(context).top + 40,
                    24,
                    40,
                  ),
                  children: [
                    Center(child: _Cover(track: track)),
                    const SizedBox(height: 22),
                    Text(
                      track.title,
                      style: AppText.title,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 6),
                    Center(child: _Byline(track: track)),
                    const SizedBox(height: 12),
                    Center(child: _Actions(track: track)),
                    const SizedBox(height: 6),
                    _Seek(player: _player),
                    _Transport(player: _player),
                    if (_player.buffering)
                      const Padding(
                        padding: EdgeInsets.only(top: 8),
                        child: Center(child: CircularProgressIndicator()),
                      ),
                    const SizedBox(height: 4),
                    _Volume(player: _player),
                    const SizedBox(height: 18),
                    _Lyrics(
                      words: _words,
                      position: _player.position,
                      onLine: _player.seek,
                    ),
                    if (_player.upNext.isNotEmpty) ...[
                      const SizedBox(height: 22),
                      Text(context.l10n.watchUpNext, style: AppText.title),
                      const SizedBox(height: 6),
                      for (final (offset, next)
                          in _player.upNext.indexed.take(50))
                        _QueueRow(
                          track: next,
                          onTap: () => _player.jumpTo(offset + 1),
                          onRemove: () => _player.removeAt(offset + 1),
                        ),
                    ],
                  ],
                ),
              ],
            ),
    );
  }
}

/// The sleeve, blurred and darkened, so the page takes its colour from the art
/// instead of from a flat black — VyseTV's backdrop.
class _Backdrop extends StatelessWidget {
  const _Backdrop({required this.url});

  final String url;

  @override
  Widget build(BuildContext context) {
    if (url.isEmpty) return ColoredBox(color: AppColors.bg);
    return Stack(
      fit: StackFit.expand,
      children: [
        ImageFiltered(
          imageFilter: ui.ImageFilter.blur(sigmaX: 40, sigmaY: 40),
          child: Image.network(
            url,
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => ColoredBox(color: AppColors.bg),
          ),
        ),
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xB30B0B0F), Color(0xF70B0B0F)],
            ),
          ),
        ),
      ],
    );
  }
}

class _Cover extends StatelessWidget {
  const _Cover({required this.track});

  final MusicTrack track;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 280,
    height: 280,
    child: ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: track.coverUrl.isEmpty
          ? const ColoredBox(
              color: AppColors.defaultSurface,
              child: Icon(Icons.music_note_rounded, size: 72),
            )
          : Image.network(
              track.coverUrl,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => const ColoredBox(
                color: AppColors.defaultSurface,
                child: Icon(Icons.music_note_rounded, size: 72),
              ),
            ),
    ),
  );
}

/// Artist, then album — both are ways out of this screen, and both are only a
/// link when the track knows where it came from.
class _Byline extends StatelessWidget {
  const _Byline({required this.track});

  final MusicTrack track;

  @override
  Widget build(BuildContext context) {
    final artist = Text(
      track.artist,
      style: AppText.caption.copyWith(
        color: track.artistId.isEmpty ? Colors.white60 : AppColors.accent,
        decoration: track.artistId.isEmpty ? null : TextDecoration.underline,
      ),
    );
    return Column(
      children: [
        if (track.artistId.isEmpty)
          artist
        else
          GestureDetector(
            onTap: () => Navigator.of(context).push(
              MusicArtistScreen.route(
                MusicArtist(
                  id: track.artistId,
                  name: track.artist,
                  pictureUrl: '',
                ),
              ),
            ),
            child: artist,
          ),
        if (track.album.isNotEmpty) ...[
          const SizedBox(height: 2),
          GestureDetector(
            onTap: () => Navigator.of(context).push(
              MusicCollectionScreen.fromYt(
                YtItem(
                  kind: YtKind.album,
                  id: track.albumId,
                  title: track.album,
                  thumb: track.coverUrl,
                ),
              ),
            ),
            child: Text(
              track.album,
              style: AppText.caption.copyWith(color: Colors.white38),
            ),
          ),
        ],
      ],
    );
  }
}

/// Like, add to a playlist, listen together — the three things you do to a song
/// rather than with it.
class _Actions extends StatelessWidget {
  const _Actions({required this.track});

  final MusicTrack track;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      LikeButton(track: track, size: 26),
      const SizedBox(width: 26),
      MusicTap(
        onTap: () => showAddToPlaylist(context, [track]),
        label: 'Add to playlist',
        radius: 20,
        child: const Icon(Icons.playlist_add_rounded, size: 26),
      ),
      const SizedBox(width: 26),
      MusicTap(
        onTap: () => showMusicPartySheet(context),
        label: 'Listen together',
        radius: 20,
        child: const Icon(Icons.groups_rounded, size: 26),
      ),
    ],
  );
}

class _Seek extends StatelessWidget {
  const _Seek({required this.player});

  final MusicNowPlayingView player;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<Duration>(
    valueListenable: player.position,
    builder: (context, position, _) => ValueListenableBuilder<Duration>(
      valueListenable: player.duration,
      builder: (context, duration, _) {
        final total = duration.inMilliseconds;
        final at = position.inMilliseconds.clamp(0, total == 0 ? 1 : total);
        return Column(
          children: [
            Slider(
              value: total == 0 ? 0 : at.toDouble(),
              max: total == 0 ? 1 : total.toDouble(),
              onChanged: total == 0
                  ? null
                  : (v) => player.seek(Duration(milliseconds: v.round())),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(clockOf(position.inSeconds), style: AppText.caption),
                Text(clockOf(duration.inSeconds), style: AppText.caption),
              ],
            ),
          ],
        );
      },
    ),
  );
}

/// Shuffle, back, play/pause, forward, repeat — the row VyseTV's player has.
class _Transport extends StatelessWidget {
  const _Transport({required this.player});

  final MusicNowPlayingView player;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      _Icon(
        icon: Icons.shuffle_rounded,
        onTap: () async => player.toggleShuffle(),
        label: context.l10n.shuffle,
        tinted: player.shuffle,
      ),
      const SizedBox(width: 22),
      _Icon(
        icon: Icons.skip_previous_rounded,
        onTap: player.previous,
        label: 'Previous',
      ),
      const SizedBox(width: 16),
      MusicTap(
        onTap: () => player.toggle(),
        label: player.playing ? 'Pause' : 'Play',
        radius: 34,
        child: Icon(
          player.playing
              ? Icons.pause_circle_filled_rounded
              : Icons.play_circle_fill_rounded,
          size: 64,
        ),
      ),
      const SizedBox(width: 16),
      _Icon(
        icon: Icons.skip_next_rounded,
        onTap: player.next,
        label: 'Next',
      ),
      const SizedBox(width: 22),
      _Icon(
        icon: player.repeat == LoopMode.one
            ? Icons.repeat_one_rounded
            : Icons.repeat_rounded,
        onTap: () async => player.cycleRepeat(),
        label: 'Repeat',
        tinted: player.repeat != LoopMode.off,
      ),
    ],
  );
}

class _Icon extends StatelessWidget {
  const _Icon({
    required this.icon,
    required this.onTap,
    required this.label,
    this.tinted = false,
  });

  final IconData icon;
  final Future<void> Function() onTap;
  final String label;
  final bool tinted;

  @override
  Widget build(BuildContext context) => MusicTap(
    onTap: () => onTap(),
    label: label,
    radius: 22,
    child: Icon(
      icon,
      size: 30,
      color: tinted ? AppColors.accent : Colors.white70,
    ),
  );
}

class _Volume extends StatelessWidget {
  const _Volume({required this.player});

  final MusicNowPlayingView player;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      const Icon(Icons.volume_down_rounded, size: 20, color: Colors.white54),
      Expanded(
        child: Slider(
          value: player.volume.clamp(0, 100),
          max: 100,
          onChanged: player.setVolume,
        ),
      ),
      const Icon(Icons.volume_up_rounded, size: 20, color: Colors.white54),
    ],
  );
}

/// The words, with the line being sung picked out and tappable to seek there.
class _Lyrics extends StatelessWidget {
  const _Lyrics({
    required this.words,
    required this.position,
    required this.onLine,
  });

  final Future<LyricsData>? words;
  final ValueListenable<Duration> position;
  final Future<void> Function(Duration at) onLine;

  @override
  Widget build(BuildContext context) {
    final pending = words;
    if (pending == null) return const SizedBox.shrink();
    return FutureBuilder<LyricsData>(
      future: pending,
      builder: (context, snap) {
        final data = snap.data;
        if (data == null) return const SizedBox.shrink();
        if (data.isSynced && data.syncedLines.isNotEmpty) {
          return ValueListenableBuilder<Duration>(
            valueListenable: position,
            builder: (context, at, _) {
              final active = data.activeLineIndex(at);
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final (i, line) in data.syncedLines.indexed)
                    MusicTap(
                      onTap: () => onLine(line.timestamp),
                      label: line.text,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Text(
                          line.text,
                          style: AppText.body.copyWith(
                            color: i == active
                                ? AppColors.accent
                                : Colors.white54,
                            fontWeight: i == active
                                ? FontWeight.w700
                                : FontWeight.w400,
                          ),
                        ),
                      ),
                    ),
                ],
              );
            },
          );
        }
        final plain = data.plainLyrics.trim();
        if (plain.isEmpty) return const SizedBox.shrink();
        return Text(plain, style: AppText.body.copyWith(color: Colors.white60));
      },
    );
  }
}

class _QueueRow extends StatelessWidget {
  const _QueueRow({
    required this.track,
    required this.onTap,
    required this.onRemove,
  });

  final MusicTrack track;
  final VoidCallback onTap;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(child: SongRow(track: track, onTap: onTap, showLike: false)),
      MusicTap(
        onTap: onRemove,
        label: 'Remove from queue',
        radius: 18,
        child: const Padding(
          padding: EdgeInsets.all(8),
          child: Icon(Icons.close_rounded, size: 18, color: Colors.white54),
        ),
      ),
    ],
  );
}
