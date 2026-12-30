import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/audiobooks/audiobook_model.dart';
import '../../core/audiobooks/audiobook_player.dart';
import '../../core/audiobooks/audiobook_scraper.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import 'audiobook_details_screen.dart';
import 'audiobook_ui.dart';

/// One query, every source that answers, filtered by the source it came from.
class AudiobooksSearchScreen extends StatefulWidget {
  const AudiobooksSearchScreen({
    super.key,
    this.initialQuery,
    this.scraper,
    this.player,
  });

  final String? initialQuery;
  final AudiobookScraper? scraper;
  final AudiobookPlayerView? player;

  @override
  State<AudiobooksSearchScreen> createState() => _AudiobooksSearchScreenState();
}

class _AudiobooksSearchScreenState extends State<AudiobooksSearchScreen> {
  late final AudiobookScraper _scraper = widget.scraper ?? AudiobookScraper();
  late final _text = TextEditingController(text: widget.initialQuery ?? '');

  List<Audiobook> _books = const [];
  bool _loading = false;
  bool _searched = false;
  String? _error;
  String? _only;
  String _query = '';
  StreamSubscription<List<Audiobook>>? _sub;

  @override
  void initState() {
    super.initState();
    final first = widget.initialQuery?.trim() ?? '';
    if (first.isNotEmpty) _run(first);
  }

  @override
  void dispose() {
    _sub?.cancel();
    _text.dispose();
    super.dispose();
  }

  void _run(String value) {
    final query = value.trim();
    _sub?.cancel();
    setState(() {
      _query = query;
      _books = const [];
      _error = null;
      _only = null;
      _loading = query.isNotEmpty;
      _searched = query.isNotEmpty;
    });
    if (query.isEmpty) return;
    _sub = _scraper
        .searchProgressive(query)
        .listen(
          (books) {
            if (!mounted) return;
            setState(() {
              _books = books;
              _loading = false;
            });
          },
          onError: (Object e) {
            if (!mounted) return;
            setState(() {
              _error = '$e';
              _loading = false;
            });
          },
          cancelOnError: true,
        );
  }

  List<Audiobook> get _visible => _only == null
      ? _books
      : [
          for (final b in _books)
            if (b.source == _only) b,
        ];

  List<AudiobookSource> get _sources => [
    for (final s in AudiobookSource.values)
      if (_books.any((b) => b.source == s.id)) s,
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        backgroundColor: AppColors.bg,
        elevation: 0,
        titleSpacing: 0,
        title: TextField(
          controller: _text,
          autofocus: widget.initialQuery == null,
          textInputAction: TextInputAction.search,
          onSubmitted: _run,
          style: AppText.body.copyWith(color: AppColors.textPrimary),
          decoration: InputDecoration(
            isDense: true,
            border: InputBorder.none,
            hintText: 'Titles and authors',
            hintStyle: AppText.body.copyWith(color: AppColors.textTertiary),
            suffixIcon: _text.text.isEmpty
                ? null
                : IconButton(
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () {
                      _text.clear();
                      _run('');
                    },
                  ),
          ),
          onChanged: (v) => setState(() {}),
        ),
      ),
      body: Column(
        children: [
          if (_sources.length > 1)
            SizedBox(
              height: 44,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: ChoiceChip(
                      label: const Text('All'),
                      selected: _only == null,
                      onSelected: (_) => setState(() => _only = null),
                    ),
                  ),
                  for (final s in _sources)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: ChoiceChip(
                        label: Text(s.label),
                        selected: _only == s.id,
                        onSelected: (_) => setState(() => _only = s.id),
                      ),
                    ),
                ],
              ),
            ),
          Expanded(child: _body()),
        ],
      ),
    );
  }

  Widget _body() {
    if (!_searched) {
      return const EmptyNote(
        icon: Icons.search_rounded,
        title: 'Search eight audiobook sources at once',
        body: 'Type a title or an author.',
      );
    }
    if (_loading && _books.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null && _books.isEmpty) {
      return EmptyNote(
        icon: Icons.wifi_off_rounded,
        title: "Couldn't search right now",
        body: 'Check your connection and try again.',
        action: ('Try again', () => _run(_query)),
      );
    }
    final books = _visible;
    if (books.isEmpty) {
      return EmptyNote(
        icon: Icons.search_off_rounded,
        title: 'No audiobooks for "$_query"',
        body: 'Try the author, or fewer words.',
      );
    }
    return GridView.builder(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 132,
        crossAxisSpacing: 12,
        mainAxisSpacing: 16,
        childAspectRatio: 0.52,
      ),
      itemCount: books.length,
      itemBuilder: (context, i) => BookCard(
        book: books[i],
        width: double.infinity,
        progress: widget.player?.progressFor(books[i]),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => AudiobookDetailsScreen(
              books[i],
              scraper: widget.scraper,
              player: widget.player,
            ),
          ),
        ),
      ),
    );
  }
}
