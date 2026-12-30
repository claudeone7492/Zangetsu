import 'package:flutter/material.dart';

import '../../core/audiobooks/audiobook_model.dart';
import '../../core/audiobooks/audiobook_player.dart';
import '../../core/audiobooks/audiobook_scraper.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';

/// The pieces every audiobook screen draws: a cover, a card, a row, a shelf.
/// One copy each, so a book looks the same in search, on the home shelves and
/// in Continue listening.

class BookCover extends StatelessWidget {
  const BookCover({
    super.key,
    required this.url,
    this.width = 120,
    this.height,
    this.radius = 10,
  });

  final String url;
  final double width;
  final double? height;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final cover = ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: url.isEmpty
          ? _fallback()
          : Image.network(
              url,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => _fallback(),
            ),
    );
    // A card in a grid hands down its own width: take it, and let the aspect
    // ratio pick the height instead of asking for an infinite one.
    if (!width.isFinite) {
      return AspectRatio(aspectRatio: 1 / 1.45, child: cover);
    }
    return SizedBox(width: width, height: height ?? width * 1.45, child: cover);
  }

  Widget _fallback() => ColoredBox(
    color: AppColors.surface2,
    child: Icon(
      Icons.menu_book_rounded,
      color: AppColors.textTertiary,
      size: width.isFinite ? width * .34 : 26,
    ),
  );
}

/// A thin line under a card: how far into the book the listener is.
class ProgressLine extends StatelessWidget {
  const ProgressLine({super.key, required this.fraction});

  final double fraction;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(2),
    child: LinearProgressIndicator(
      value: fraction.clamp(0, 1),
      minHeight: 3,
      backgroundColor: AppColors.hairline,
      valueColor: AlwaysStoppedAnimation<Color>(AppColors.accent),
    ),
  );
}

/// A book as a poster: cover, title, author, and a line if it is part-read.
class BookCard extends StatelessWidget {
  const BookCard({
    super.key,
    required this.book,
    required this.onTap,
    this.progress,
    this.width = 118,
    this.chapterLabel,
    this.fraction,
  });

  final Audiobook book;
  final VoidCallback onTap;
  final BookProgress? progress;
  final double width;
  final String? chapterLabel;

  /// How much of the book is behind the listener, when the chapter count is
  /// known. Unknown books draw the label alone rather than a bar that lies.
  final double? fraction;

  @override
  Widget build(BuildContext context) {
    final p = progress;
    return SizedBox(
      width: width,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            BookCover(url: book.coverImage, width: width),
            const SizedBox(height: 8),
            Text(
              book.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppText.caption.copyWith(
                color: AppColors.textPrimary,
                fontWeight: FontWeight.w600,
                height: 1.25,
              ),
            ),
            if (book.author != null && book.author!.isNotEmpty) ...[
              const SizedBox(height: 2),
              Text(
                book.author!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppText.caption.copyWith(
                  color: AppColors.textTertiary,
                  fontSize: 11,
                ),
              ),
            ],
            if (p != null) ...[
              if (fraction != null) ...[
                const SizedBox(height: 6),
                ProgressLine(fraction: fraction!),
              ],
              const SizedBox(height: 4),
              Text(
                chapterLabel ??
                    'Chapter ${p.chapter + 1} · ${clockOf(p.position)}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppText.caption.copyWith(
                  color: AppColors.textTertiary,
                  fontSize: 10.5,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// A book as a line: cover, title, author, progress.
class BookRow extends StatelessWidget {
  const BookRow({
    super.key,
    required this.book,
    required this.onTap,
    this.progress,
    this.trailing,
    this.subtitle,
  });

  final Audiobook book;
  final VoidCallback onTap;
  final BookProgress? progress;
  final Widget? trailing;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final p = progress;
    final source = AudiobookSource.byId(book.source)?.label;
    final under = subtitle ??
        [
          if (book.author case final a? when a.isNotEmpty) a,
          if (p != null) 'Chapter ${p.chapter + 1} · ${clockOf(p.position)}' else
            ?source,
        ].join(' · ');
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
        child: Row(
          children: [
            BookCover(url: book.coverImage, width: 46),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    book.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.body.copyWith(
                      color: AppColors.textPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    under,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.caption.copyWith(
                      color: AppColors.textTertiary,
                    ),
                  ),
                ],
              ),
            ),
            if (trailing != null) ...[const SizedBox(width: 8), trailing!],
          ],
        ),
      ),
    );
  }
}

/// A shelf heading, with an optional word on the right.
class SectionHead extends StatelessWidget {
  const SectionHead({
    super.key,
    required this.title,
    this.trailing,
    this.onTap,
  });

  final String title;
  final String? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 18, 8, 10),
    child: Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: AppText.headline.copyWith(color: AppColors.textPrimary),
          ),
        ),
        if (trailing != null)
          TextButton(
            onPressed: onTap,
            child: Text(
              trailing!,
              style: AppText.caption.copyWith(color: AppColors.accent),
            ),
          ),
      ],
    ),
  );
}

/// A horizontal shelf: fixed-height row of cards, a spinner while it fills.
class ShelfStrip extends StatelessWidget {
  const ShelfStrip({
    super.key,
    required this.title,
    required this.future,
    required this.onOpen,
    this.height = 250,
    this.trailing,
    this.onSeeAll,
  });

  final String title;
  final Future<List<Audiobook>> future;
  final void Function(Audiobook book) onOpen;
  final double height;
  final String? trailing;
  final VoidCallback? onSeeAll;

  @override
  Widget build(BuildContext context) => FutureBuilder<List<Audiobook>>(
    future: future,
    builder: (context, snap) {
      final books = snap.data ?? const <Audiobook>[];
      if (books.isEmpty) {
        if (snap.connectionState == ConnectionState.waiting) {
          return SizedBox(
            height: height + 30,
            child: const Center(child: CircularProgressIndicator()),
          );
        }
        return const SizedBox.shrink();
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionHead(title: title, trailing: trailing, onTap: onSeeAll),
          SizedBox(
            height: height,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: books.length,
              separatorBuilder: (_, _) => const SizedBox(width: 12),
              itemBuilder: (context, i) => BookCard(
                book: books[i],
                onTap: () => onOpen(books[i]),
              ),
            ),
          ),
        ],
      );
    },
  );
}

/// A wrapped row of chips — a search to start from, or a source to keep.
class ChipRow extends StatelessWidget {
  const ChipRow({
    super.key,
    required this.labels,
    required this.onPick,
    this.selected,
  });

  final List<String> labels;
  final void Function(String label) onPick;
  final String? selected;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16),
    child: Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final label in labels)
          ChoiceChip(
            label: Text(label),
            selected: selected == label,
            onSelected: (_) => onPick(label),
          ),
      ],
    ),
  );
}

/// Nothing here yet: an icon, a line of what, a line of why.
class EmptyNote extends StatelessWidget {
  const EmptyNote({
    super.key,
    required this.icon,
    required this.title,
    this.body,
    this.action,
  });

  final IconData icon;
  final String title;
  final String? body;
  final (String, VoidCallback)? action;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 34, color: AppColors.textTertiary),
          const SizedBox(height: 12),
          Text(
            title,
            textAlign: TextAlign.center,
            style: AppText.body.copyWith(
              color: AppColors.textPrimary,
              fontWeight: FontWeight.w600,
            ),
          ),
          if (body != null) ...[
            const SizedBox(height: 6),
            Text(
              body!,
              textAlign: TextAlign.center,
              style: AppText.caption.copyWith(color: AppColors.textTertiary),
            ),
          ],
          if (action != null) ...[
            const SizedBox(height: 12),
            TextButton(onPressed: action!.$2, child: Text(action!.$1)),
          ],
        ],
      ),
    ),
  );
}
