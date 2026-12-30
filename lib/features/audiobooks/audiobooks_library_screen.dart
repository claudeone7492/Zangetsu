import 'package:flutter/material.dart';

import '../../core/audiobooks/audiobook_downloads.dart';
import '../../core/audiobooks/audiobook_model.dart';
import '../../core/audiobooks/audiobook_player.dart';
import '../../core/audiobooks/audiobook_scraper.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import 'audiobook_details_screen.dart';
import 'audiobook_player_screen.dart';
import 'audiobook_ui.dart';

/// The books that are yours: the ones you are part-way through, and the ones
/// whose chapters are on this device.
class AudiobooksLibraryScreen extends StatefulWidget {
  const AudiobooksLibraryScreen({
    super.key,
    this.scraper,
    this.player,
    this.downloads,
  });

  final AudiobookScraper? scraper;
  final AudiobookPlayerView? player;
  final AudiobookDownloads? downloads;

  @override
  State<AudiobooksLibraryScreen> createState() => _AudiobooksLibraryScreenState();
}

class _AudiobooksLibraryScreenState extends State<AudiobooksLibraryScreen> {
  late final AudiobookPlayerView _player = widget.player ?? AudiobookPlayer.instance;
  late final AudiobookDownloads _downloads =
      widget.downloads ?? AudiobookDownloads.instance;

  @override
  void initState() {
    super.initState();
    _downloads.changed.addListener(_refresh);
    _downloads.initialize().then((_) => _refresh());
  }

  @override
  void dispose() {
    _downloads.changed.removeListener(_refresh);
    super.dispose();
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  void _open(Audiobook book) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => AudiobookDetailsScreen(
        book,
        scraper: widget.scraper,
        player: widget.player,
        downloads: widget.downloads,
      ),
    ),
  );

  void _play(Audiobook book, int chapter) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => AudiobookPlayerScreen(player: _player),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final saved = _downloads.savedBooks();
    final ids = saved.keys.toList()..sort();
    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        backgroundColor: AppColors.bg,
        elevation: 0,
        title: Text(
          'Your books',
          style: AppText.title.copyWith(color: AppColors.textPrimary),
        ),
      ),
      body: ListenableBuilder(
        listenable: _player.recents,
        builder: (context, _) {
          final marks = _player.recents.value;
          return ListView(
            padding: const EdgeInsets.only(bottom: 28),
            children: [
              if (marks.isNotEmpty) ...[
                const SectionHead(title: 'Continue listening'),
                for (final mark in marks)
                  BookRow(
                    book: mark.book,
                    progress: mark,
                    onTap: () => _open(mark.book),
                    trailing: IconButton(
                      tooltip: 'Remove from Continue listening',
                      icon: const Icon(
                        Icons.close_rounded,
                        size: 18,
                        color: AppColors.textTertiary,
                      ),
                      onPressed: () => _player.forget(mark.book),
                    ),
                  ),
              ],
              SectionHead(
                title: 'On this device',
                trailing: ids.isEmpty ? null : '${ids.length}',
              ),
              if (ids.isEmpty)
                const EmptyNote(
                  icon: Icons.download_outlined,
                  title: 'No books downloaded yet',
                  body:
                      'Open a book and press Download: its chapters are then '
                      'here, playable with no connection.',
                )
              else
                for (final id in ids)
                  Builder(
                    builder: (context) {
                      final chapters = saved[id]!;
                      final book = _downloads.bookOf(chapters.first);
                      final here = chapters.where((c) => c.done).length;
                      if (book == null) return const SizedBox.shrink();
                      return BookRow(
                        book: book,
                        subtitle: '$here of ${chapters.length} chapters here',
                        onTap: () => _open(book),
                        trailing: IconButton(
                          tooltip: 'Play',
                          icon: const Icon(Icons.play_arrow_rounded),
                          onPressed: () => _play(book, 0),
                        ),
                      );
                    },
                  ),
            ],
          );
        },
      ),
    );
  }
}
