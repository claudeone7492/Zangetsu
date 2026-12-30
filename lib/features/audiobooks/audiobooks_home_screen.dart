import 'package:flutter/material.dart';

import '../../core/audiobooks/audiobook_model.dart';
import '../../core/audiobooks/audiobook_player.dart';
import '../../core/audiobooks/audiobook_scraper.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import 'audiobook_details_screen.dart';
import 'audiobook_player_screen.dart';
import 'audiobook_ui.dart';
import 'audiobooks_library_screen.dart';
import 'audiobooks_search_screen.dart';

/// Audiobooks, as a place rather than a search box: what you are part-way
/// through, a few searches to start from, and shelves that fill themselves.
class AudiobooksHomeScreen extends StatefulWidget {
  const AudiobooksHomeScreen({super.key, this.scraper, this.player});

  /// A test's own source, so nothing here waits on a network.
  final AudiobookScraper? scraper;
  final AudiobookPlayerView? player;

  @override
  State<AudiobooksHomeScreen> createState() => _AudiobooksHomeScreenState();
}

class _AudiobooksHomeScreenState extends State<AudiobooksHomeScreen> {
  static const shelves = <(String, String)>[
    ('Popular right now', 'bestseller'),
    ('Fantasy', 'fantasy'),
    ('Mystery & thriller', 'mystery thriller'),
    ('Science fiction', 'science fiction'),
    ('Self-improvement', 'self help'),
    ('Biography & memoir', 'biography'),
    ('Classics', 'classic novel'),
  ];

  static const ideas = [
    'Fantasy',
    'Thriller',
    'Romance',
    'Horror',
    'History',
    'Business',
    'Philosophy',
    'Detective',
    'Young adult',
    'Poetry',
    'Adventure',
    'Comedy',
  ];

  /// One search per shelf, kept while this screen is alive: scrolling back
  /// up or rebuilding does not ask eight sites the same question again.
  final _cache = <String, Future<List<Audiobook>>>{};

  late final AudiobookScraper _scraper = widget.scraper ?? AudiobookScraper();
  late final AudiobookPlayerView _player =
      widget.player ?? AudiobookPlayer.instance;

  Future<List<Audiobook>> _shelf(String query) => _cache[query] ??=
      _scraper.search(query).catchError((Object e) {
        _cache.remove(query);
        throw e;
      });

  void _open(Audiobook book) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => AudiobookDetailsScreen(
        book,
        scraper: widget.scraper,
        player: widget.player,
      ),
    ),
  );

  void _search([String? query]) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => AudiobooksSearchScreen(
        initialQuery: query,
        scraper: widget.scraper,
        player: widget.player,
      ),
    ),
  );

  void _library() => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => AudiobooksLibraryScreen(
        scraper: widget.scraper,
        player: widget.player,
      ),
    ),
  );

  void _resume(BookProgress mark) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => AudiobookPlayerScreen(player: _player),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        backgroundColor: AppColors.bg,
        elevation: 0,
        title: Text(
          'Audiobooks',
          style: AppText.title.copyWith(color: AppColors.textPrimary),
        ),
        actions: [
          IconButton(
            tooltip: 'Search',
            icon: const Icon(Icons.search_rounded),
            onPressed: () => _search(),
          ),
          IconButton(
            tooltip: 'Your books',
            icon: const Icon(Icons.library_books_outlined),
            onPressed: _library,
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 28),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
            child: GestureDetector(
              onTap: () => _search(),
              child: Container(
                height: 46,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(23),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.search_rounded,
                      size: 20,
                      color: AppColors.textTertiary,
                    ),
                    const SizedBox(width: 10),
                    Text(
                      'Titles and authors',
                      style: AppText.body.copyWith(
                        color: AppColors.textTertiary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          _ContinueListening(player: _player, onOpen: _resume),
          SectionHead(
            title: 'Start somewhere',
            trailing: 'Your books',
            onTap: _library,
          ),
          ChipRow(labels: ideas, onPick: (label) => _search(label)),
          const SizedBox(height: 8),
          for (final (title, query) in shelves)
            ShelfStrip(
              title: title,
              future: _shelf(query),
              onOpen: _open,
              trailing: 'See all',
              onSeeAll: () => _search(query),
            ),
        ],
      ),
    );
  }
}

/// What the listener is part-way through, with the chapter they stopped on.
class _ContinueListening extends StatelessWidget {
  const _ContinueListening({required this.player, required this.onOpen});

  final AudiobookPlayerView player;
  final void Function(BookProgress mark) onOpen;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: player.recents,
    builder: (context, _) {
      final marks = player.recents.value;
      if (marks.isEmpty) return const SizedBox.shrink();
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionHead(title: 'Continue listening'),
          SizedBox(
            height: 250,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: marks.length,
              separatorBuilder: (_, _) => const SizedBox(width: 12),
              itemBuilder: (context, i) {
                final mark = marks[i];
                return BookCard(
                  book: mark.book,
                  progress: mark,
                  chapterLabel: mark.chapterTitle,
                  onTap: () => onOpen(mark),
                );
              },
            ),
          ),
        ],
      );
    },
  );
}
