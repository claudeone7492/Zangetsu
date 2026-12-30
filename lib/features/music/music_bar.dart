import 'package:flutter/material.dart';

import '../../core/music/music_player.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import 'music_now_playing_screen.dart';
import 'music_now_playing_view.dart';
import 'music_focus.dart';
import 'music_ui.dart';

/// The strip above the dock that keeps the song in sight on every screen, the
/// way VyseTV's `MusicBar` does: cover, title, play/pause, skip, and a hairline
/// of progress along the bottom. Tapping it opens the player.
///
/// Before this the only way back to a playing song was to find the music tab
/// again, and the only pause was inside a page you might not be on.
class MusicBar extends StatelessWidget {
  const MusicBar({super.key, this.view, this.onOpen});

  /// Injected by tests, which have no sound card to build a player on.
  final MusicNowPlayingView? view;

  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final injected = view;
    if (injected != null) return _Bar(player: injected, onOpen: onOpen);
    return ValueListenableBuilder<bool>(
      valueListenable: MusicPlayer.exists,
      builder: (context, started, _) => started
          ? _Bar(player: PlayerMusicView(), onOpen: onOpen)
          : const SizedBox.shrink(),
    );
  }
}

class _Bar extends StatefulWidget {
  const _Bar({required this.player, this.onOpen});

  final MusicNowPlayingView player;
  final VoidCallback? onOpen;

  @override
  State<_Bar> createState() => _BarState();
}

class _BarState extends State<_Bar> {
  @override
  void initState() {
    super.initState();
    widget.player.addListener(_changed);
  }

  @override
  void dispose() {
    widget.player.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final track = widget.player.current;
    if (track == null) return const SizedBox.shrink();
    return Material(
      color: AppColors.surface,
      child: InkWell(
        onTap: () {
          if (widget.onOpen != null) return widget.onOpen!();
          Navigator.of(context).push(MusicNowPlayingScreen.route());
        },
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 6, 6, 6),
              child: Row(
                children: [
                  Cover(url: track.coverUrl, size: 40, radius: 8),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          track.title,
                          style: AppText.body.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          track.artist,
                          style: AppText.caption.copyWith(
                            color: Colors.white54,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  _BarButton(
                    icon: widget.player.playing
                        ? Icons.pause_rounded
                        : Icons.play_arrow_rounded,
                    label: widget.player.playing ? 'Pause' : 'Play',
                    onTap: () => widget.player.toggle(),
                  ),
                  _BarButton(
                    icon: Icons.skip_next_rounded,
                    label: 'Next',
                    onTap: () => widget.player.next(),
                  ),
                ],
              ),
            ),
            ValueListenableBuilder<Duration>(
              valueListenable: widget.player.position,
              builder: (context, at, _) => ValueListenableBuilder<Duration>(
                valueListenable: widget.player.duration,
                builder: (context, total, _) {
                  final done = total.inMilliseconds == 0
                      ? 0.0
                      : (at.inMilliseconds / total.inMilliseconds).clamp(0.0, 1.0);
                  return LinearProgressIndicator(
                    value: done,
                    minHeight: 2,
                    backgroundColor: Colors.white12,
                    valueColor: AlwaysStoppedAnimation(AppColors.accent),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BarButton extends StatelessWidget {
  const _BarButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Future<void> Function() onTap;

  @override
  Widget build(BuildContext context) => MusicTap(
    onTap: () => onTap(),
    label: label,
    radius: 20,
    child: Padding(
      padding: const EdgeInsets.all(8),
      child: Icon(icon, size: 26),
    ),
  );
}
