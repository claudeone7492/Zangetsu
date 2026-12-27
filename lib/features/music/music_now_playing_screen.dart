import 'package:flutter/material.dart';

import '../../core/music/music_track.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../l10n/l10n.dart';
import 'music_focus.dart';
import 'music_artist_screen.dart';
import 'music_now_playing_view.dart';
import 'music_party.dart';
import 'music_party_sheet.dart';

/// The screen behind a playing song: art, controls, the words, and what is next.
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
      backgroundColor: AppColors.defaultBg,
      appBar: AppBar(
        backgroundColor: AppColors.defaultBg,
        title: Text(context.l10n.music, style: AppText.title),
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
          : ListView(
              padding: const EdgeInsets.all(20),
              children: [
                _Art(track: track),
                const SizedBox(height: 18),
                Text(track.title, style: AppText.title),
                const SizedBox(height: 4),
                // Tapping the name is how a listener gets from a song to the
                // rest of that artist's work, so it only becomes a link when
                // the track knows which artist it is.
                if (track.artistId.isEmpty)
                  Text(track.artist, style: AppText.caption)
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
                    child: Text(
                      track.artist,
                      style: AppText.caption.copyWith(
                        color: AppColors.accent,
                        decoration: TextDecoration.underline,
                      ),
                    ),
                  ),
                const SizedBox(height: 12),
                _Seek(player: _player),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    _Control(
                      icon: Icons.skip_previous_rounded,
                      onTap: _player.previous,
                      label: track.title,
                    ),
                    const SizedBox(width: 18),
                    _Control(
                      icon: _player.playing
                          ? Icons.pause_circle_filled_rounded
                          : Icons.play_circle_fill_rounded,
                      size: 52,
                      onTap: _player.toggle,
                      label: track.title,
                    ),
                    const SizedBox(width: 18),
                    _Control(
                      icon: Icons.skip_next_rounded,
                      onTap: _player.next,
                      label: track.title,
                    ),
                  ],
                ),
                if (_player.buffering)
                  const Padding(
                    padding: EdgeInsets.only(top: 8),
                    child: Center(child: CircularProgressIndicator()),
                  ),
                const SizedBox(height: 24),
                _Words(words: _words),
                if (_player.upNext.isNotEmpty) ...[
                  const SizedBox(height: 24),
                  Text(context.l10n.watchUpNext, style: AppText.title),
                  const SizedBox(height: 8),
                  for (final (offset, next) in _player.upNext.indexed.take(20))
                    ListTile(
                      dense: true,
                      title: Text(next.title, style: AppText.body),
                      subtitle: Text(next.artist, style: AppText.caption),
                      onTap: () => _player.jumpTo(offset + 1),
                    ),
                ],
              ],
            ),
    );
  }
}

class _Art extends StatelessWidget {
  const _Art({required this.track});
  final MusicTrack track;

  @override
  Widget build(BuildContext context) => Center(
    child: SizedBox(
      width: 320,
      height: 320,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: track.coverUrl.isEmpty
            ? const ColoredBox(
                color: AppColors.defaultSurface,
                child: Icon(Icons.music_note_rounded, size: 72),
              )
            : Image.network(
                track.coverUrl,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => const ColoredBox(
                  color: AppColors.defaultSurface,
                  child: Icon(Icons.music_note_rounded, size: 72),
                ),
              ),
      ),
    ),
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
      builder: (context, duration, __) {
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
                Text(_clock(position), style: AppText.caption),
                Text(_clock(duration), style: AppText.caption),
              ],
            ),
          ],
        );
      },
    ),
  );

  static String _clock(Duration d) =>
      '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';
}

class _Control extends StatelessWidget {
  const _Control({
    required this.icon,
    required this.onTap,
    required this.label,
    this.size = 34,
  });

  final IconData icon;
  final Future<void> Function() onTap;
  final String label;
  final double size;

  @override
  Widget build(BuildContext context) => MusicTap(
    onTap: () => onTap(),
    label: label,
    radius: size,
    child: Icon(icon, size: size),
  );
}

class _Words extends StatelessWidget {
  const _Words({required this.words});
  final Future<LyricsData>? words;

  @override
  Widget build(BuildContext context) {
    final pending = words;
    if (pending == null) return const SizedBox.shrink();
    return FutureBuilder<LyricsData>(
      future: pending,
      builder: (context, snap) {
        final data = snap.data;
        final lines = data?.isSynced == true && data!.syncedLines.isNotEmpty
            ? data.syncedLines.map((l) => l.text).join('\n')
            : (data?.plainLyrics ?? '');
        if (lines.trim().isEmpty) return const SizedBox.shrink();
        return Text(lines, style: AppText.caption);
      },
    );
  }
}
