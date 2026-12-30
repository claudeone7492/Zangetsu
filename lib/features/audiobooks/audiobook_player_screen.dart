import 'dart:ui';

import 'package:flutter/material.dart';

import '../../core/audiobooks/audiobook_player.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import 'audiobook_ui.dart';

/// The book playing: cover, chapter, a seek bar, the chapter controls, and the
/// rest of the book under it. One page, because a listener who opened the book
/// wants the queue as much as the buttons.
class AudiobookPlayerScreen extends StatefulWidget {
  const AudiobookPlayerScreen({super.key, required this.player});

  final AudiobookPlayerView player;

  @override
  State<AudiobookPlayerScreen> createState() => _AudiobookPlayerScreenState();
}

class _AudiobookPlayerScreenState extends State<AudiobookPlayerScreen> {
  AudiobookPlayerView get p => widget.player;

  Future<void> _sleepMenu() async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: AppColors.surface,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 8),
            ListTile(
              title: const Text('Off'),
              trailing: p.sleeping ? const Icon(Icons.check_rounded) : null,
              onTap: () => Navigator.of(context).pop('off'),
            ),
            ListTile(
              title: const Text('End of this chapter'),
              trailing: p.sleepAtChapterEnd
                  ? const Icon(Icons.check_rounded)
                  : null,
              onTap: () => Navigator.of(context).pop('chapter'),
            ),
            for (final minutes in [15, 30, 45, 60])
              ListTile(
                title: Text('$minutes minutes'),
                onTap: () => Navigator.of(context).pop('$minutes'),
              ),
          ],
        ),
      ),
    );
    if (!mounted || choice == null) return;
    switch (choice) {
      case 'off':
        p.clearSleepTimer();
      case 'chapter':
        p.sleepAtEndOfChapter();
      default:
        p.setSleepTimer(Duration(minutes: int.parse(choice)));
    }
  }

  Future<void> _queue() async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.surface,
      isScrollControlled: true,
      builder: (context) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: .6,
        maxChildSize: .92,
        builder: (context, controller) => ListenableBuilder(
          listenable: p,
          builder: (context, _) => ListView.builder(
            controller: controller,
            itemCount: p.chapters.length + 1,
            itemBuilder: (context, i) {
              if (i == 0) {
                return Padding(
                  padding: const EdgeInsets.fromLTRB(20, 18, 20, 8),
                  child: Text(
                    '${p.chapters.length} chapters',
                    style: AppText.body.copyWith(
                      color: AppColors.textPrimary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                );
              }
              final index = i - 1;
              final chapter = p.chapters[index];
              final current = index == p.chapter;
              return ListTile(
                leading: current
                    ? Icon(
                        Icons.graphic_eq_rounded,
                        color: AppColors.accent,
                        size: 18,
                      )
                    : Text(
                        '${index + 1}',
                        style: AppText.caption.copyWith(
                          color: AppColors.textTertiary,
                        ),
                      ),
                title: Text(
                  chapter.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.body.copyWith(
                    color: current
                        ? AppColors.accent
                        : AppColors.textSecondary,
                    fontWeight: current ? FontWeight.w600 : FontWeight.w400,
                  ),
                ),
                onTap: () {
                  p.jumpToChapter(index);
                  Navigator.of(context).pop();
                },
              );
            },
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bg,
      body: ListenableBuilder(
        listenable: p,
        builder: (context, _) {
          final book = p.book;
          if (book == null) {
            return const EmptyNote(
              icon: Icons.headphones_rounded,
              title: 'Nothing playing',
              body: 'Open a book and press Listen.',
            );
          }
          return Stack(
            children: [
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                height: 420,
                child: ClipRect(
                  child: IgnorePointer(
                    child: ImageFiltered(
                      imageFilter: ImageFilter.blur(sigmaX: 46, sigmaY: 46),
                      child: Opacity(
                        opacity: .4,
                        child: book.coverImage.isEmpty
                            ? ColoredBox(color: AppColors.surface2)
                            : Image.network(
                                book.coverImage,
                                fit: BoxFit.cover,
                                errorBuilder: (_, _, _) =>
                                    ColoredBox(color: AppColors.surface2),
                              ),
                      ),
                    ),
                  ),
                ),
              ),
              SafeArea(
                child: ListView(
                  padding: const EdgeInsets.only(bottom: 24),
                  children: [
                    Row(
                      children: [
                        IconButton(
                          icon: const Icon(Icons.keyboard_arrow_down_rounded),
                          onPressed: () => Navigator.of(context).maybePop(),
                        ),
                        Expanded(
                          child: Text(
                            'Now playing',
                            textAlign: TextAlign.center,
                            style: AppText.caption.copyWith(
                              color: AppColors.textTertiary,
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Chapters',
                          icon: const Icon(Icons.list_rounded),
                          onPressed: _queue,
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Center(
                      child: BookCover(
                        url: book.coverImage,
                        width: 232,
                        radius: 14,
                      ),
                    ),
                    const SizedBox(height: 22),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      child: Column(
                        children: [
                          Text(
                            book.title,
                            maxLines: 2,
                            textAlign: TextAlign.center,
                            overflow: TextOverflow.ellipsis,
                            style: AppText.headline.copyWith(
                              color: AppColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            p.currentChapter?.title ??
                                (book.author ?? 'Chapter ${p.chapter + 1}'),
                            maxLines: 1,
                            textAlign: TextAlign.center,
                            overflow: TextOverflow.ellipsis,
                            style: AppText.caption.copyWith(
                              color: AppColors.textTertiary,
                            ),
                          ),
                          if (book.author != null &&
                              book.author!.isNotEmpty &&
                              p.currentChapter != null)
                            Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Text(
                                book.author!,
                                style: AppText.caption.copyWith(
                                  color: AppColors.accent,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    _SeekBar(player: p),
                    const SizedBox(height: 4),
                    _Controls(player: p),
                    const SizedBox(height: 10),
                    _Extras(player: p, onSleep: _sleepMenu),
                    if (p.error != null)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(24, 14, 24, 0),
                        child: Text(
                          p.error!,
                          textAlign: TextAlign.center,
                          style: AppText.caption.copyWith(
                            color: AppColors.danger,
                          ),
                        ),
                      ),
                    const SizedBox(height: 18),
                    if (p.hasNext)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(24, 0, 24, 6),
                        child: Text(
                          'Up next',
                          style: AppText.caption.copyWith(
                            color: AppColors.textTertiary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    for (var i = p.chapter + 1; i < p.chapters.length; i++)
                      ListTile(
                        dense: true,
                        onTap: () => p.jumpToChapter(i),
                        leading: Text(
                          '${i + 1}',
                          style: AppText.caption.copyWith(
                            color: AppColors.textTertiary,
                          ),
                        ),
                        title: Text(
                          p.chapters[i].title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppText.body.copyWith(
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _SeekBar extends StatelessWidget {
  const _SeekBar({required this.player});

  final AudiobookPlayerView player;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<Duration>(
    valueListenable: player.position,
    builder: (context, position, _) => ValueListenableBuilder<Duration>(
      valueListenable: player.duration,
      builder: (context, duration, _) {
        final total = duration.inMilliseconds;
        final value = total <= 0
            ? 0.0
            : (position.inMilliseconds / total).clamp(0.0, 1.0);
        return Column(
          children: [
            SliderTheme(
              data: SliderTheme.of(context).copyWith(
                trackHeight: 3,
                thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
                overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
              ),
              child: Slider(
                value: value,
                onChanged: total <= 0
                    ? null
                    : (v) => player.seek(
                        Duration(milliseconds: (v * total).round()),
                      ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 30),
              child: Row(
                children: [
                  Text(
                    clockOf(position),
                    style: AppText.caption.copyWith(
                      color: AppColors.textTertiary,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    clockOf(duration),
                    style: AppText.caption.copyWith(
                      color: AppColors.textTertiary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    ),
  );
}

class _Controls extends StatelessWidget {
  const _Controls({required this.player});

  final AudiobookPlayerView player;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      IconButton(
        tooltip: 'Previous chapter',
        iconSize: 30,
        onPressed: player.hasPrev || player.position.value > Duration.zero
            ? player.previousChapter
            : null,
        icon: const Icon(Icons.skip_previous_rounded),
      ),
      const SizedBox(width: 4),
      IconButton(
        tooltip: 'Back 15 seconds',
        iconSize: 26,
        onPressed: () => player.skipBy(const Duration(seconds: -15)),
        icon: const Icon(Icons.replay_10_rounded),
      ),
      const SizedBox(width: 4),
      Container(
        decoration: BoxDecoration(
          color: AppColors.accent,
          shape: BoxShape.circle,
        ),
        child: IconButton(
          iconSize: 34,
          tooltip: player.playing ? 'Pause' : 'Play',
          onPressed: player.loading ? null : player.toggle,
          icon: Icon(
            player.loading
                ? Icons.hourglass_bottom_rounded
                : player.playing
                ? Icons.pause_rounded
                : Icons.play_arrow_rounded,
            color: Colors.white,
          ),
        ),
      ),
      const SizedBox(width: 4),
      IconButton(
        tooltip: 'Forward 30 seconds',
        iconSize: 26,
        onPressed: () => player.skipBy(const Duration(seconds: 30)),
        icon: const Icon(Icons.forward_30_rounded),
      ),
      const SizedBox(width: 4),
      IconButton(
        tooltip: 'Next chapter',
        iconSize: 30,
        onPressed: player.hasNext ? player.nextChapter : null,
        icon: const Icon(Icons.skip_next_rounded),
      ),
    ],
  );
}

class _Extras extends StatelessWidget {
  const _Extras({required this.player, required this.onSleep});

  final AudiobookPlayerView player;
  final VoidCallback onSleep;

  @override
  Widget build(BuildContext context) {
    final speed = player.speed;
    final sleep = player.sleepAtChapterEnd
        ? 'Chapter end'
        : player.sleepAt == null
        ? 'Sleep'
        : 'Sleep';
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _Pill(
          label: speed == speed.roundToDouble()
              ? '${speed.toStringAsFixed(0)}×'
              : '$speed×',
          icon: Icons.speed_rounded,
          active: speed != 1,
          onTap: () {
            final player = this.player;
            if (player is AudiobookPlayer) {
              player.cycleSpeed();
            } else {
              player.setSpeed(speed >= 2 ? .75 : (speed + .25).clamp(.75, 2));
            }
          },
        ),
        const SizedBox(width: 10),
        _Pill(
          label: sleep,
          icon: player.sleeping
              ? Icons.bedtime_rounded
              : Icons.bedtime_outlined,
          active: player.sleeping,
          onTap: onSleep,
        ),
      ],
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({
    required this.label,
    required this.icon,
    required this.onTap,
    this.active = false,
  });

  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final bool active;

  @override
  Widget build(BuildContext context) => InkWell(
    borderRadius: BorderRadius.circular(20),
    onTap: onTap,
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: active ? AppColors.accentSoft : AppColors.surface,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            size: 16,
            color: active ? AppColors.accent : AppColors.textSecondary,
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: AppText.caption.copyWith(
              color: active ? AppColors.accent : AppColors.textSecondary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    ),
  );
}
