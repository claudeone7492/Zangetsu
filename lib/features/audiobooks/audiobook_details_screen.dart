import 'dart:async';
import 'dart:ui';

import 'package:flutter/material.dart';

import '../../core/audiobooks/audiobook_downloads.dart';
import '../../core/audiobooks/audiobook_model.dart';
import '../../core/audiobooks/audiobook_player.dart';
import '../../core/audiobooks/audiobook_scraper.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../core/ui/app_toast.dart';
import 'audiobook_player_screen.dart';
import 'audiobook_ui.dart';

/// One book: its cover, who wrote it, Listen or Resume, and every chapter with
/// the one being heard marked, what is on this device marked, and a download
/// for the rest.
class AudiobookDetailsScreen extends StatefulWidget {
  const AudiobookDetailsScreen(
    this.book, {
    super.key,
    this.scraper,
    this.player,
    this.downloads,
  });

  final Audiobook book;
  final AudiobookScraper? scraper;
  final AudiobookPlayerView? player;
  final AudiobookDownloads? downloads;

  @override
  State<AudiobookDetailsScreen> createState() => _AudiobookDetailsScreenState();
}

class _AudiobookDetailsScreenState extends State<AudiobookDetailsScreen> {
  late final AudiobookScraper _scraper = widget.scraper ?? AudiobookScraper();
  late final AudiobookPlayerView _player = widget.player ?? AudiobookPlayer.instance;
  late final AudiobookDownloads _downloads =
      widget.downloads ?? AudiobookDownloads.instance;

  List<AudiobookChapter> _chapters = const [];
  bool _loading = true;
  String? _error;

  Audiobook get book => widget.book;

  @override
  void initState() {
    super.initState();
    _downloads.changed.addListener(_refresh);
    unawaited(_downloads.initialize().then((_) => _refresh()));
    unawaited(_load());
  }

  @override
  void dispose() {
    _downloads.changed.removeListener(_refresh);
    super.dispose();
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final chapters = await _scraper.chapters(book);
      if (!mounted) return;
      setState(() {
        _chapters = chapters;
        _loading = false;
        if (chapters.isEmpty) _error = 'This book has no playable chapters today.';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = "Couldn't load chapters. $e";
      });
    }
  }

  /// Chapters as this device can play them: a downloaded chapter keeps its
  /// file, so the book plays on a plane.
  List<AudiobookChapter> get _playable => playableChapters(
    _chapters,
    localPath: (i) => _downloads.savedChapter(book.uuid, i)?.path,
  );

  Future<void> _play({int? index}) async {
    if (_chapters.isEmpty) return;
    final already = _player.isLoaded(book);
    if (already && (index == null || index == _player.chapter)) {
      if (!_player.playing) await _player.toggle();
    } else {
      await _player.play(book, _playable, chapterIndex: index);
    }
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => AudiobookPlayerScreen(player: _player),
      ),
    );
  }

  Future<void> _download({int? only}) async {
    final added = await _downloads.downloadBook(
      book,
      _chapters,
      which: only == null ? null : [only],
    );
    if (!mounted) return;
    showAppToast(
      context,
      only != null
          ? 'Downloading ${_chapters[only].title}'
          : added == 0
          ? 'Every chapter is already here'
          : '$added chapter${added == 1 ? '' : 's'} queued',
    );
  }

  int get _savedCount {
    var n = 0;
    for (var i = 0; i < _chapters.length; i++) {
      if (_downloads.savedChapter(book.uuid, i) != null) n++;
    }
    return n;
  }

  @override
  Widget build(BuildContext context) {
    final source = AudiobookSource.byId(book.source)?.label;
    return Scaffold(
      backgroundColor: AppColors.bg,
      body: Stack(
        children: [
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: 340,
            child: ClipRect(
              child: IgnorePointer(
                child: ImageFiltered(
                  imageFilter: ImageFilter.blur(sigmaX: 38, sigmaY: 38),
                  child: Opacity(
                    opacity: .35,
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
              padding: const EdgeInsets.only(bottom: 28),
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: IconButton(
                    icon: const Icon(Icons.arrow_back_rounded),
                    onPressed: () => Navigator.of(context).maybePop(),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 18),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      BookCover(url: book.coverImage, width: 132, radius: 12),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (source != null)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.accentSoft,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  source,
                                  style: AppText.caption.copyWith(
                                    color: AppColors.accent,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            const SizedBox(height: 8),
                            Text(
                              book.title,
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                              style: AppText.headline.copyWith(
                                color: AppColors.textPrimary,
                                height: 1.15,
                              ),
                            ),
                            if (book.author != null &&
                                book.author!.isNotEmpty) ...[
                              const SizedBox(height: 6),
                              Text(
                                book.author!,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppText.caption.copyWith(
                                  color: AppColors.accent,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: ListenableBuilder(
                    listenable: _player,
                    builder: (context, _) => _actions(),
                  ),
                ),
                const SizedBox(height: 8),
                _chapterList(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _actions() {
    final saved = _player.progressFor(book);
    final loaded = _player.isLoaded(book);
    final label = _chapters.isEmpty
        ? (_error != null ? 'Unavailable' : 'Loading…')
        : loaded && _player.playing
        ? 'Now playing'
        : saved != null
        ? 'Resume'
        : 'Listen';
    final here = _savedCount;
    final all = _chapters.isNotEmpty && here == _chapters.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 10,
          runSpacing: 10,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            FilledButton.icon(
              onPressed: _chapters.isEmpty ? null : () => _play(),
              icon: Icon(
                loaded && _player.playing
                    ? Icons.graphic_eq_rounded
                    : Icons.play_arrow_rounded,
              ),
              label: Text(label),
            ),
            if (_chapters.isNotEmpty)
              OutlinedButton.icon(
                onPressed: all ? null : () => _download(),
                icon: Icon(
                  all ? Icons.download_done_rounded : Icons.download_rounded,
                ),
                label: Text(
                  all
                      ? 'Downloaded'
                      : here == 0
                      ? 'Download'
                      : '$here of ${_chapters.length}',
                ),
              ),
          ],
        ),
        if (saved != null) ...[
          const SizedBox(height: 10),
          Text(
            '${saved.chapterTitle ?? 'Chapter ${saved.chapter + 1}'} · ${clockOf(saved.position)}',
            style: AppText.caption.copyWith(color: AppColors.textTertiary),
          ),
        ],
      ],
    );
  }

  Widget _chapterList() {
    if (_loading) {
      return const Padding(
        padding: EdgeInsets.all(32),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (_error != null) {
      return EmptyNote(
        icon: Icons.wifi_off_rounded,
        title: _error!,
        action: ('Try again', _load),
      );
    }
    final current = _player.isLoaded(book)
        ? _player.chapter
        : _player.progressFor(book)?.chapter;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 8),
          child: Text(
            '${_chapters.length} chapters',
            style: AppText.body.copyWith(
              color: AppColors.textPrimary,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        for (var i = 0; i < _chapters.length; i++)
          _ChapterRow(
            number: i + 1,
            title: _chapters[i].title,
            current: i == current,
            playing: i == current && _player.isLoaded(book) && _player.playing,
            saved: _downloads.savedChapter(book.uuid, i) != null,
            onTap: () => _play(index: i),
            onDownload: () => _download(only: i),
          ),
      ],
    );
  }
}

class _ChapterRow extends StatelessWidget {
  const _ChapterRow({
    required this.number,
    required this.title,
    required this.current,
    required this.playing,
    required this.saved,
    required this.onTap,
    required this.onDownload,
  });

  final int number;
  final String title;
  final bool current;
  final bool playing;
  final bool saved;
  final VoidCallback onTap;
  final VoidCallback onDownload;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          SizedBox(
            width: 28,
            child: playing
                ? Icon(
                    Icons.graphic_eq_rounded,
                    size: 17,
                    color: AppColors.accent,
                  )
                : Text(
                    '$number',
                    style: AppText.caption.copyWith(
                      color: current
                          ? AppColors.accent
                          : AppColors.textTertiary,
                    ),
                  ),
          ),
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppText.body.copyWith(
                color: current
                    ? AppColors.textPrimary
                    : AppColors.textSecondary,
                fontWeight: current ? FontWeight.w600 : FontWeight.w400,
              ),
            ),
          ),
          IconButton(
            tooltip: saved ? 'On this device' : 'Download this chapter',
            onPressed: saved ? null : onDownload,
            icon: Icon(
              saved
                  ? Icons.download_done_rounded
                  : Icons.download_outlined,
              size: 19,
              color: saved ? AppColors.accent : AppColors.textTertiary,
            ),
          ),
        ],
      ),
    ),
  );
}
