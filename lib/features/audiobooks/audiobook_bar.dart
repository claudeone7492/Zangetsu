import 'package:flutter/material.dart';

import '../../core/audiobooks/audiobook_player.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import 'audiobook_player_screen.dart';
import 'audiobook_ui.dart';

/// The book playing, in a line above the dock, so a listener can leave the
/// player and still get back to it in one tap.
class AudiobookBar extends StatelessWidget {
  const AudiobookBar({super.key, this.player});

  final AudiobookPlayerView? player;

  @override
  Widget build(BuildContext context) {
    final p = player ?? AudiobookPlayer.instance;
    return ListenableBuilder(
      listenable: p,
      builder: (context, _) {
        final book = p.book;
        if (book == null) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.fromLTRB(10, 0, 10, 6),
          child: Material(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(14),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => AudiobookPlayerScreen(player: p),
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: Row(
                  children: [
                    BookCover(url: book.coverImage, width: 34, radius: 7),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            p.currentChapter?.title ?? book.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppText.caption.copyWith(
                              color: AppColors.textPrimary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            book.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppText.caption.copyWith(
                              color: AppColors.textTertiary,
                              fontSize: 11,
                            ),
                          ),
                          const SizedBox(height: 4),
                          ValueListenableBuilder<Duration>(
                            valueListenable: p.position,
                            builder: (context, position, _) =>
                                ValueListenableBuilder<Duration>(
                                  valueListenable: p.duration,
                                  builder: (context, duration, _) {
                                    final total = duration.inMilliseconds;
                                    return ProgressLine(
                                      fraction: total <= 0
                                          ? 0
                                          : position.inMilliseconds / total,
                                    );
                                  },
                                ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: p.playing ? 'Pause' : 'Play',
                      onPressed: p.toggle,
                      icon: Icon(
                        p.playing
                            ? Icons.pause_rounded
                            : Icons.play_arrow_rounded,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    IconButton(
                      tooltip: 'Next chapter',
                      onPressed: p.hasNext ? p.nextChapter : null,
                      icon: const Icon(
                        Icons.skip_next_rounded,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
