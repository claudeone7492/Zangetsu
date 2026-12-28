import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/di/injector.dart';
import '../../core/manga/cross_source_merge.dart';
import '../../core/manga/manga_mirrors.dart';
import '../../core/models/episode.dart';
import '../../core/models/media_item.dart';
import '../../core/repository/source_repository.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../l10n/l10n.dart';
import '../reader/manga_reader_screen.dart';

/// "Read on another site": the same manga on the other sites installed, at the
/// chapter you are on.
///
/// Ported from VyseTV 1.1.8's merged manga chapters. The links found are kept
/// (see [MergedMangaLinks]), so the sheet opens with them next time instead of
/// searching again.
Future<void> showMergedChaptersSheet(
  BuildContext context, {
  required MediaItem item,
  required String title,
  required List<Episode> chapters,
  required int currentIndex,
  int? malId,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.settingsCard,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (_) => _MergedChaptersSheet(
      item: item,
      title: title,
      chapters: chapters,
      currentIndex: currentIndex,
      malId: malId,
    ),
  );
}

class _MergedChaptersSheet extends StatefulWidget {
  const _MergedChaptersSheet({
    required this.item,
    required this.title,
    required this.chapters,
    required this.currentIndex,
    this.malId,
  });

  final MediaItem item;
  final String title;
  final List<Episode> chapters;
  final int currentIndex;
  final int? malId;

  @override
  State<_MergedChaptersSheet> createState() => _MergedChaptersSheetState();
}

class _MergedChaptersSheetState extends State<_MergedChaptersSheet> {
  late final String _key = normalizeTitleKey(widget.title);
  List<MangaMirror> _links = const [];
  bool _searching = false;
  bool _searched = false;
  String? _busyId;

  @override
  void initState() {
    super.initState();
    _links = MergedMangaLinks.linksFor(_key);
    MergedMangaLinks.revision.addListener(_onLinksChanged);
  }

  @override
  void dispose() {
    MergedMangaLinks.revision.removeListener(_onLinksChanged);
    super.dispose();
  }

  void _onLinksChanged() {
    if (!mounted) return;
    setState(() => _links = MergedMangaLinks.linksFor(_key));
  }

  Episode? get _current =>
      widget.currentIndex >= 0 && widget.currentIndex < widget.chapters.length
      ? widget.chapters[widget.currentIndex]
      : null;

  Future<void> _find() async {
    setState(() => _searching = true);
    final repo = sl<SourceRepository>();
    try {
      final found = await MangaMirrors.find(
        widget.title,
        sourceIds: repo.mangaReadableSources.map((s) => s.id),
        ownSourceId: widget.item.sourceId,
        search: (id, query) => repo.search(query, sourceId: id),
      );
      await MergedMangaLinks.addAll(_key, found);
      if (mounted) {
        setState(() {
          _searched = true;
          _links = MergedMangaLinks.linksFor(_key);
        });
      }
    } catch (_) {
      if (mounted) setState(() => _searched = true);
    } finally {
      if (mounted) setState(() => _searching = false);
    }
  }

  Future<void> _open(MangaMirror mirror) async {
    setState(() => _busyId = mirror.id);
    final repo = sl<SourceRepository>();
    try {
      final list = await MangaMirrors.chaptersOf(
        mirror,
        chapters: (m) async =>
            (await repo.detail(m.url, sourceId: m.sourceId)).episodes,
      );
      if (!mounted) return;
      if (list.isEmpty) {
        setState(() => _busyId = null);
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(context.l10n.noChapters)));
        return;
      }
      final index = MergedMangaLinks.linksFor(_key).isNotEmpty
          ? MangaMirrors.indexFor(
              list,
              current: _current,
              fallback: widget.currentIndex.clamp(0, list.length - 1),
            )
          : MangaMirrors.indexFor(list, current: _current);
      final navigator = Navigator.of(context);
      navigator.pop();
      await navigator.push(
        MaterialPageRoute<void>(
          builder: (_) => MangaReaderScreen(
            sourceId: mirror.sourceId,
            showId: mirror.id,
            showUrl: mirror.url,
            showTitle: mirror.title,
            cover: mirror.cover,
            chapters: list,
            startIndex: index,
            malId: widget.malId,
          ),
        ),
      );
    } catch (_) {
      if (mounted) {
        setState(() => _busyId = null);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(context.l10n.sourceNotAnswering(mirror.title)),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final maxHeight = MediaQuery.sizeOf(context).height * 0.7;
    return SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxHeight),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 12, 6),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      l10n.readElsewhere,
                      style: AppText.title.copyWith(
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: l10n.close,
                    icon: const Icon(Icons.close_rounded),
                    color: AppColors.textTertiary,
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
            if (_searching)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_links.isEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                child: Text(
                  _searched ? l10n.noOtherSites : l10n.findOnOtherSitesHint,
                  style: AppText.caption,
                ),
              )
            else
              Flexible(
                child: ListView.builder(
                  shrinkWrap: true,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  itemCount: _links.length,
                  itemBuilder: (_, i) {
                    final mirror = _links[i];
                    final busy = _busyId == mirror.id;
                    return ListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                      leading: CircleAvatar(
                        backgroundColor: AppColors.surface2,
                        backgroundImage: (mirror.cover ?? '').isEmpty
                            ? null
                            : NetworkImage(
                                mirror.cover!,
                                headers: mirror.coverHeaders,
                              ),
                        child: (mirror.cover ?? '').isEmpty
                            ? const Icon(Icons.menu_book_rounded, size: 18)
                            : null,
                      ),
                      title: Text(
                        mirror.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.body.copyWith(
                          color: AppColors.textPrimary,
                        ),
                      ),
                      subtitle: Text(
                        sl<SourceRepository>().displayName(mirror.sourceId),
                        style: AppText.caption,
                      ),
                      trailing: busy
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.chevron_right_rounded),
                      onTap: busy ? null : () => _open(mirror),
                      onLongPress: () =>
                          MergedMangaLinks.removeLink(_key, mirror),
                    );
                  },
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
              child: OutlinedButton.icon(
                onPressed: _searching ? null : _find,
                icon: const Icon(Icons.travel_explore_rounded, size: 18),
                label: Text(
                  _links.isEmpty ? l10n.findOnOtherSites : l10n.searchAgain,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
