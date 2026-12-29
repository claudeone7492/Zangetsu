import 'package:flutter/material.dart';

import '../../core/telegram/telegram_source.dart';
import '../../core/telegram/telegram_video_feed.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../core/ui/captioned_grid.dart';
import '../../l10n/l10n.dart';
import 'telegram_play.dart';

/// Height of the caption strip under a video card.
///
/// Fixed, so a title cannot make one cell taller than the rest: the picture
/// takes the top of the cell and the caption keeps its 62 pixels. The name and
/// the value are VyseTV's, because the grid's proportions depend on them.
const double tgCaption = 62.0;

/// How many skeleton cards stand in for a grid that is loading.
const int _skeletons = 8;

/// A grid of video cards (or their skeletons), as slivers.
///
/// Ported from VyseTV's `tgVideoGrid`: the same 200-pixel card on a phone and
/// 300 on a TV, the same 9:16 art with [tgCaption] underneath, and the same
/// three states below the grid — an error with a retry, an empty answer, or
/// nothing while the first page is still coming.
List<Widget> tgVideoGrid(
  BuildContext context,
  TgVideoFeed feed, {
  required String empty,
  required String emptyBody,
  bool showChat = false,
}) {
  final width = MediaQuery.sizeOf(context).width;
  final phone = width < 600;
  final inset = width < 600 ? 16.0 : 24.0;
  final count =
      feed.videos.length + (feed.loading && feed.videos.isEmpty ? _skeletons : 0);
  return [
    if (count > 0)
      SliverPadding(
        padding: EdgeInsets.fromLTRB(inset, 4, inset, 8),
        sliver: captionedGrid(
          maxWidth: phone ? 200 : 300,
          aspect: 9 / 16,
          caption: tgCaption,
          itemCount: count,
          itemBuilder: (context, i) {
            if (i >= feed.videos.length) {
              return const _TgSkeletonCard();
            }
            final video = feed.videos[i];
            return TgVideoCard(
              video: video,
              showChat: showChat,
              onTap: () => openTelegramVideo(context, video),
            );
          },
        ),
      ),
    if (feed.error != null)
      SliverToBoxAdapter(
        child: _TgNotice(
          icon: Icons.cloud_off_rounded,
          title: context.l10n.telegramFailed,
          body: feed.error!,
          actionLabel: context.l10n.tryAgain,
          onAction: feed.retry,
        ),
      )
    else if (feed.isEmpty)
      SliverToBoxAdapter(
        child: _TgNotice(
          icon: Icons.video_library_outlined,
          title: empty,
          body: emptyBody,
        ),
      )
    else if (feed.loading && feed.videos.isNotEmpty)
      const SliverToBoxAdapter(
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: 20),
          child: Center(
            child: SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(strokeWidth: 2.4),
            ),
          ),
        ),
      ),
  ];
}

/// One video: the art on top, the title and its facts in [tgCaption] below.
class TgVideoCard extends StatelessWidget {
  const TgVideoCard({
    super.key,
    required this.video,
    required this.onTap,
    this.onLongPress,
    this.showChat = false,
  });

  final TelegramStream video;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  /// Name the channel it is from. Used where a list can mix channels.
  final bool showChat;

  @override
  Widget build(BuildContext context) {
    final title = video.title.trim().isEmpty
        ? context.l10n.telegramVideoFallback
        : video.title.trim();
    final facts = [if (!showChat) _date(video.publishedAt)]
        .whereType<String>()
        .join(' · ');
    return InkWell(
      onTap: onTap,
      onLongPress: onLongPress,
      borderRadius: BorderRadius.circular(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: TgThumb(video: video)),
          SizedBox(
            height: tgCaption,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(2, 8, 2, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.body.copyWith(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      height: 1.25,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    facts,
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.caption.copyWith(
                      fontSize: 11.5,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// `2026-12-10`, or empty when the post carried no timestamp.
  static String _date(DateTime? value) {
    if (value == null) return '';
    final local = value.toLocal();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${local.year}-${two(local.month)}-${two(local.day)}';
  }
}

/// The card's picture: its thumbnail, or a play mark on a dim panel.
class TgThumb extends StatelessWidget {
  const TgThumb({super.key, required this.video});

  final TelegramStream video;

  @override
  Widget build(BuildContext context) {
    final thumb = video.thumbnailUrl;
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: Stack(
        fit: StackFit.expand,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [AppColors.surface2, AppColors.surface],
              ),
            ),
          ),
          if (thumb != null)
            Image.network(
              thumb,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => const SizedBox.shrink(),
            ),
          if (thumb == null)
            Center(
              child: Icon(
                Icons.movie_outlined,
                size: 34,
                color: Colors.white.withValues(alpha: .55),
              ),
            ),
          Positioned(
            right: 8,
            bottom: 8,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: .55),
                shape: BoxShape.circle,
              ),
              child: const Padding(
                padding: EdgeInsets.all(6),
                child: Icon(Icons.play_arrow_rounded, size: 20),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TgSkeletonCard extends StatelessWidget {
  const _TgSkeletonCard();

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Expanded(
        child: ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: ColoredBox(
            color: AppColors.surface2.withValues(alpha: .45),
          ),
        ),
      ),
      const SizedBox(height: tgCaption),
    ],
  );
}

class _TgNotice extends StatelessWidget {
  const _TgNotice({
    required this.icon,
    required this.title,
    required this.body,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String body;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final label = actionLabel;
    final action = onAction;
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 32, 24, 24),
      child: Column(
        children: [
          Icon(icon, size: 44, color: AppColors.textTertiary),
          const SizedBox(height: 12),
          Text(title, textAlign: TextAlign.center, style: AppText.body),
          const SizedBox(height: 6),
          Text(
            body,
            textAlign: TextAlign.center,
            style: AppText.caption.copyWith(color: AppColors.textSecondary),
          ),
          if (label != null && action != null) ...[
            const SizedBox(height: 16),
            FilledButton(onPressed: action, child: Text(label)),
          ],
        ],
      ),
    );
  }
}
