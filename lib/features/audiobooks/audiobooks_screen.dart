import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/audiobooks/audiobook_downloads.dart';
import '../../core/audiobooks/audiobook_model.dart';
import '../../core/audiobooks/audiobook_scraper.dart';
import '../../core/di/injector.dart';
import '../../core/models/episode.dart';
import '../../core/models/video_source.dart';
import '../../core/playback/resume_store.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../core/ui/app_toast.dart';
import '../../l10n/l10n.dart';
import '../player/player_screen.dart';

/// Audiobooks from the eight sources that answered the live probe: search
/// across all of them at once, then play a book chapter by chapter.
class AudiobooksScreen extends StatefulWidget {
  const AudiobooksScreen({super.key});

  @override
  State<AudiobooksScreen> createState() => _AudiobooksScreenState();
}

class _AudiobooksScreenState extends State<AudiobooksScreen> {
  final _scraper = AudiobookScraper();
  final _search = TextEditingController();

  List<Audiobook> _books = const [];
  bool _loading = false;
  bool _searched = false;
  String? _error;
  AudiobookSource? _only;
  StreamSubscription<List<Audiobook>>? _sub;

  @override
  void dispose() {
    _sub?.cancel();
    _search.dispose();
    super.dispose();
  }

  void _run(String value) {
    final query = value.trim();
    _sub?.cancel();
    if (query.isEmpty) {
      setState(() {
        _books = const [];
        _searched = false;
        _error = null;
        _loading = false;
      });
      return;
    }
    setState(() {
      _books = const [];
      _loading = true;
      _error = null;
    });
    _sub = _scraper
        .searchProgressive(query)
        .listen(
          (books) {
            if (!mounted) return;
            setState(() {
              _books = books;
              _loading = false;
              _searched = true;
            });
          },
          onError: (Object e) {
            if (!mounted) return;
            setState(() {
              _error = '$e';
              _loading = false;
              _searched = true;
            });
          },
          cancelOnError: true,
        );
  }

  List<Audiobook> get _visible => _only == null
      ? _books
      : _books.where((b) => b.source == _only!.id).toList();

  Iterable<AudiobookSource> get _sourcesInResults =>
      AudiobookSource.values.where((s) => _books.any((b) => b.source == s.id));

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
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: TextField(
              controller: _search,
              onSubmitted: _run,
              textInputAction: TextInputAction.search,
              style: AppText.body.copyWith(color: AppColors.textPrimary),
              decoration: InputDecoration(
                isDense: true,
                prefixIcon: const Icon(Icons.search_rounded),
                hintText: context.l10n.searchAudiobooks,
                hintStyle: AppText.body.copyWith(color: AppColors.textTertiary),
                suffixIcon: _search.text.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.close_rounded),
                        onPressed: () {
                          _search.clear();
                          _run('');
                        },
                      ),
              ),
            ),
          ),
          if (_searched && _books.isNotEmpty)
            SizedBox(
              height: 40,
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
                  for (final source in _sourcesInResults)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: ChoiceChip(
                        label: Text(source.label),
                        selected: _only == source,
                        onSelected: (_) => setState(() => _only = source),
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
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) {
      return _centered('Audiobooks are unreachable right now.\n$_error');
    }
    if (!_searched) {
      return _centered(
        'Search eight audiobook sources at once.\n'
        'Tap a book to see its chapters.',
      );
    }
    final books = _visible;
    if (books.isEmpty) return _centered('No audiobooks for that search.');
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(8, 0, 8, 24),
      itemCount: books.length,
      separatorBuilder: (_, _) =>
          const Divider(color: AppColors.hairline, height: 1),
      itemBuilder: (context, i) => _tile(books[i]),
    );
  }

  Widget _centered(String text) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: AppText.body.copyWith(color: AppColors.textSecondary),
      ),
    ),
  );

  Widget _tile(Audiobook book) {
    final source = AudiobookSource.byId(book.source);
    return ListTile(
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => AudiobookDetailScreen(book)),
      ),
      leading: SizedBox(
        width: 44,
        height: 60,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: book.coverImage.isEmpty
              ? Container(
                  color: AppColors.surface,
                  child: const Icon(
                    Icons.menu_book_rounded,
                    color: AppColors.textTertiary,
                  ),
                )
              : Image.network(
                  book.coverImage,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => Container(
                    color: AppColors.surface,
                    child: const Icon(
                      Icons.menu_book_rounded,
                      color: AppColors.textTertiary,
                    ),
                  ),
                ),
        ),
      ),
      title: Text(
        book.title,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: AppText.body.copyWith(color: AppColors.textPrimary),
      ),
      subtitle: Text(
        [if (book.author != null) book.author!, ?source?.label].join(' · '),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: AppText.caption.copyWith(color: AppColors.textSecondary),
      ),
    );
  }
}

/// The download state of one chapter, as a button: save, a spinner while it
/// writes, a tick when it is here, and a retry when it failed.
class _ChapterSave extends StatelessWidget {
  const _ChapterSave({
    required this.item,
    required this.onSave,
    required this.onRetry,
  });

  final AudiobookChapterDownload item;
  final VoidCallback onSave;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    switch (item.state) {
      case AudiobookDownloadState.done when item.path.isNotEmpty:
        return IconButton(
          tooltip: 'On this device',
          onPressed: null,
          icon: Icon(
            Icons.download_done_rounded,
            color: AppColors.accent.withValues(alpha: 0.7),
          ),
        );
      case AudiobookDownloadState.queued:
      case AudiobookDownloadState.running:
        return const Padding(
          padding: EdgeInsets.all(12),
          child: SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        );
      case AudiobookDownloadState.failed:
        return IconButton(
          tooltip: item.error ?? 'Try again',
          onPressed: onRetry,
          icon: const Icon(Icons.refresh_rounded, color: AppColors.danger),
        );
      case AudiobookDownloadState.done:
        return IconButton(
          tooltip: 'Save this chapter',
          onPressed: onSave,
          icon: const Icon(
            Icons.download_outlined,
            color: AppColors.textTertiary,
          ),
        );
    }
  }
}

/// One book: cover, chapters, and playback. Chapters are handed to the player
/// as episodes so next/previous walk the book.
class AudiobookDetailScreen extends StatefulWidget {
  const AudiobookDetailScreen(this.book, {super.key});

  final Audiobook book;

  @override
  State<AudiobookDetailScreen> createState() => _AudiobookDetailScreenState();
}

class _AudiobookDetailScreenState extends State<AudiobookDetailScreen> {
  final _scraper = AudiobookScraper();

  List<AudiobookChapter> _chapters = const [];
  bool _loading = true;
  String? _error;
  final _downloads = AudiobookDownloads.instance;

  @override
  void initState() {
    super.initState();
    _downloads.changed.addListener(_onDownloads);
    unawaited(_downloads.initialize().then((_) => _onDownloads()));
    _load();
  }

  @override
  void dispose() {
    _downloads.changed.removeListener(_onDownloads);
    super.dispose();
  }

  void _onDownloads() {
    if (mounted) setState(() {});
  }

  Future<void> _saveChapter(int index) =>
      _downloads.downloadBook(widget.book, _chapters, which: [index]);

  Future<void> _saveAll() async {
    final added = await _downloads.downloadBook(widget.book, _chapters);
    if (!mounted) return;
    showAppToast(
      context,
      added == 0
          ? 'Every chapter is already here'
          : '$added chapter${added == 1 ? '' : 's'} queued',
    );
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final chapters = await _scraper.chapters(widget.book);
    if (!mounted) return;
    setState(() {
      _chapters = chapters;
      _loading = false;
      if (chapters.isEmpty) {
        _error = 'This book has no playable chapters today.';
      }
    });
  }

  Future<void> _play(int index) async {
    final book = widget.book;
    // A chapter already on this device plays from here: no address to fetch,
    // no scraper to ask, works on a plane.
    final local = [
      for (var i = 0; i < _chapters.length; i++)
        _downloads.savedChapter(book.uuid, i)?.path ?? _chapters[i].url,
    ];
    final byUrl = {
      for (var i = 0; i < _chapters.length; i++)
        if (local[i].isNotEmpty) local[i]: _chapters[i],
    };
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PlayerScreen(
          sourceId: 'audiobooks',
          episodes: [
            for (var i = 0; i < _chapters.length; i++)
              Episode(
                id: '${book.uuid}#$i',
                title: _chapters[i].title,
                number: (i + 1).toDouble(),
                url: local[i],
                thumbnail: book.coverImage.isEmpty ? null : book.coverImage,
              ),
          ],
          startIndex: index,
          resume: sl<ResumeStore>(),
          resolveSources: (episodeUrl) async => [
            VideoSource(
              url: episodeUrl,
              quality: 'audio',
              label: book.title,
              headers: byUrl[episodeUrl]?.httpHeaders ?? const {},
              container: SourceContainer.unknown,
            ),
          ],
          showTitle: book.title,
          cover: book.coverImage.isEmpty ? null : book.coverImage,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final book = widget.book;
    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        backgroundColor: AppColors.bg,
        elevation: 0,
        title: Text(
          book.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppText.title.copyWith(color: AppColors.textPrimary),
        ),
        actions: [
          if (_chapters.isNotEmpty)
            IconButton(
              tooltip: 'Download this book',
              icon: const Icon(Icons.download_for_offline_outlined),
              onPressed: _saveAll,
            ),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 88,
                  height: 120,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: book.coverImage.isEmpty
                        ? Container(
                            color: AppColors.surface,
                            child: const Icon(
                              Icons.menu_book_rounded,
                              color: AppColors.textTertiary,
                              size: 32,
                            ),
                          )
                        : Image.network(
                            book.coverImage,
                            fit: BoxFit.cover,
                            errorBuilder: (_, _, _) =>
                                Container(color: AppColors.surface),
                          ),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        book.title,
                        style: AppText.title.copyWith(
                          color: AppColors.textPrimary,
                        ),
                      ),
                      if (book.author != null) ...[
                        const SizedBox(height: 4),
                        Text(
                          book.author!,
                          style: AppText.body.copyWith(
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                      const SizedBox(height: 8),
                      Text(
                        [
                          ?AudiobookSource.byId(book.source)?.label,
                          if (!_loading)
                            _chapters.isEmpty
                                ? 'nothing playable'
                                : '${_chapters.length} chapters',
                        ].join(' · '),
                        style: AppText.caption.copyWith(
                          color: AppColors.textTertiary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const Divider(color: AppColors.hairline, height: 1),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _error != null
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            _error!,
                            textAlign: TextAlign.center,
                            style: AppText.body.copyWith(
                              color: AppColors.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextButton(
                            onPressed: _load,
                            child: const Text('Try again'),
                          ),
                        ],
                      ),
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.only(bottom: 24),
                    itemCount: _chapters.length,
                    separatorBuilder: (_, _) =>
                        const Divider(color: AppColors.hairline, height: 1),
                    itemBuilder: (context, i) {
                      final saved = _downloads.savedChapter(book.uuid, i);
                      final pending = _downloads.items.firstWhere(
                        (d) => d.bookId == book.uuid && d.chapter == i,
                        orElse: () => AudiobookChapterDownload(
                          bookId: book.uuid,
                          chapter: i,
                          chapters: _chapters.length,
                          title: _chapters[i].title,
                          url: _chapters[i].url,
                          headers: const {},
                          state: AudiobookDownloadState.done,
                          path: saved?.path ?? '',
                        ),
                      );
                      return ListTile(
                        onTap: () => _play(i),
                        leading: Icon(
                          saved != null
                              ? Icons.offline_pin_rounded
                              : Icons.play_circle_outline_rounded,
                          color: saved != null
                              ? AppColors.accent
                              : AppColors.textTertiary,
                        ),
                        title: Text(
                          _chapters[i].title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppText.body.copyWith(
                            color: AppColors.textPrimary,
                          ),
                        ),
                        trailing: _ChapterSave(
                          item: pending,
                          onSave: () => _saveChapter(i),
                          onRetry: () => _downloads.retry(pending),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
