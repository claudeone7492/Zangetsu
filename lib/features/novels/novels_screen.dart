import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';

import '../../core/models/home_section.dart';
import '../../core/models/media_item.dart';
import '../../core/models/provider_info.dart';
import '../../core/novels/novel_filters.dart';
import '../../core/novels/novel_search.dart';
import '../../core/repository/source_repository.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../core/ui/poster_card.dart';
import '../../core/vendored/novel/novel.dart';
import '../../core/vendored/novel/novel_library.dart';
import '../detail/detail_screen.dart';
import 'novel_filter_sheet.dart';

/// Novels tab, built the way VyseTV's is: Continue reading and Favourites
/// shelves, then a rail for each installed novel source with its popular list,
/// and a grid for whichever rail's "See all" you tap. Typing searches every
/// shelf's source at once.
///
/// The data comes from the LNReader plugins this install carries
/// (`lnr:<pluginId>`), so the tab needs no source list of its own.
class NovelsScreen extends StatefulWidget {
  const NovelsScreen({super.key, this.sourceId, this.initialQuery});

  /// One novel source (its rail's See all), browsed on its own.
  final String? sourceId;

  /// Opens searching for this.
  final String? initialQuery;

  @override
  State<NovelsScreen> createState() => _NovelsScreenState();
}

class _NovelsScreenState extends State<NovelsScreen> {
  final _text = TextEditingController();
  Timer? _debounce;

  late String _query = widget.initialQuery?.trim() ?? '';

  SourceRepository get _repo => GetIt.instance<SourceRepository>();

  /// How many sources get a rail: every one is a plugin call, and the rest of
  /// the list is one tap away on a rail's See all.
  static const _railLimit = 12;

  List<({String id, String name})> _sources = const [];
  final Map<String, Future<List<MediaItem>>> _rails = {};
  Future<List<NovelHit>>? _results;
  List<NovelProgress> _continuing = const [];
  bool _loadingSources = true;

  @override
  void initState() {
    super.initState();
    if (_query.isNotEmpty) _text.text = _query;
    _text.addListener(_onTyped);
    NovelFavorites.reload();
    NovelFavorites.items.addListener(_onFavourites);
    NovelHistory.revision.addListener(_onHistory);
    NovelSearchPrefs.revision.addListener(_onPrefs);
    if (widget.sourceId != null) {
      _loadSource(widget.sourceId!);
    } else {
      _loadSources();
      _loadHistory();
    }
    if (_query.isNotEmpty) _search(_query);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    NovelFavorites.items.removeListener(_onFavourites);
    NovelHistory.revision.removeListener(_onHistory);
    NovelSearchPrefs.revision.removeListener(_onPrefs);
    _text.dispose();
    super.dispose();
  }

  void _onFavourites() {
    if (mounted) setState(() {});
  }

  /// A source turned off or merging switched: re-run the search that is on
  /// screen, so the change is visible while it is made.
  void _onPrefs() {
    if (!mounted) return;
    setState(() {
      if (_query.isNotEmpty) _results = _searchAll(_query);
    });
  }

  Future<void> _openSearchSheet() async {
    final sources = _sources.isEmpty ? _repo.novelSources : _sources;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      builder: (sheet) => StatefulBuilder(
        builder: (context, setSheet) => SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 6),
                child: Row(
                  children: [
                    Text(
                      'Novel search',
                      style: AppText.title.copyWith(
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
              SwitchListTile(
                value: NovelSearchPrefs.merge,
                title: const Text('One card per title'),
                subtitle: const Text(
                  'A book several sites carry is listed once, with how many '
                  'have it',
                ),
                onChanged: (on) async {
                  await NovelSearchPrefs.setMerge(on);
                  setSheet(() {});
                },
              ),
              const Divider(color: AppColors.hairline, height: 1),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    for (final s in sources)
                      CheckboxListTile(
                        value: NovelSearchPrefs.asks(s.id),
                        title: Text(s.name, maxLines: 1),
                        onChanged: (on) async {
                          await NovelSearchPrefs.setAsks(s.id, on ?? true);
                          setSheet(() {});
                        },
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _onHistory() => _loadHistory();

  Future<void> _loadHistory() async {
    final rows = await NovelHistory.load();
    if (mounted) setState(() => _continuing = rows);
  }

  Future<void> _loadSources() async {
    final sources = _repo.novelSources;
    if (!mounted) return;
    setState(() {
      _sources = sources;
      _loadingSources = false;
    });
    for (final s in sources.take(_railLimit)) {
      _rail(s.id);
    }
  }

  Future<void> _loadSource(String sourceId) async {
    final sources = _repo.novelSources.where((s) => s.id == sourceId).toList();
    if (!mounted) return;
    setState(() {
      _sources = sources;
      _loadingSources = false;
    });
  }

  Future<List<MediaItem>> _rail(String sourceId) =>
      _rails.putIfAbsent(sourceId, () async {
        try {
          final p = await _repo.providerFor(sourceId);
          return await p.popular(page: 1);
        } catch (_) {
          return const [];
        }
      });

  void _onTyped() {
    _debounce?.cancel();
    _debounce = Timer(
      const Duration(milliseconds: 420),
      () => _search(_text.text),
    );
  }

  void _search(String q) {
    q = q.trim();
    if (!mounted || q == _query) return;
    setState(() {
      _query = q;
      _results = q.isEmpty ? null : _searchAll(q);
    });
  }

  /// Everyone at once, one rail per source that answered: a novel several sites
  /// carry is normal, and the shelves read better than one merged grid.
  Future<List<NovelHit>> _searchAll(String q) async {
    final sources = (_sources.isEmpty ? _repo.novelSources : _sources)
        .where((s) => NovelSearchPrefs.asks(s.id))
        .take(_railLimit)
        .toList();
    final out = <MediaItem>[];
    await Future.wait([
      for (final s in sources)
        () async {
          try {
            final p = await _repo.providerFor(s.id);
            final found = await p.search(q, 1);
            if (found.isNotEmpty) out.addAll(found);
          } catch (_) {}
        }(),
    ]);
    // Every source answers in its own time, so the list is put in a settled
    // order before merging: otherwise "which listing keeps the card" would
    // follow whichever host replied first.
    out.sort((a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()));
    return NovelSearchPrefs.merge
        ? mergeNovelHits(out)
        : [
            for (final item in out)
              NovelHit(item: item, sources: [item.sourceId]),
          ];
  }

  void _openItem(MediaItem item) =>
      Navigator.of(context).push(DetailScreen.route(item));

  void _openNovel(Novel n) {
    _openItem(
      MediaItem(
        id: n.path,
        title: n.title,
        cover: n.cover.isEmpty ? null : n.cover,
        url: n.path,
        type: ProviderType.novel,
        sourceId: 'lnr:${n.sourcePluginId}',
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final favs = NovelFavorites.items.value;
    return Scaffold(
      appBar: AppBar(title: Text('Novels', style: AppText.title)),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: TextField(
              controller: _text,
              textInputAction: TextInputAction.search,
              style: AppText.body,
              decoration: InputDecoration(
                hintText: 'Search novels',
                prefixIcon: const Icon(Icons.search_rounded, size: 20),
                suffixIcon: IconButton(
                  tooltip: 'Which sources to search',
                  onPressed: _openSearchSheet,
                  icon: Icon(
                    NovelSearchPrefs.merge
                        ? Icons.filter_alt_rounded
                        : Icons.filter_alt_outlined,
                    size: 20,
                  ),
                ),
                isDense: true,
                filled: true,
                fillColor: AppColors.surface,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          Expanded(
            child: _query.isNotEmpty
                ? _SearchResults(results: _results, onOpen: _openItem)
                : _hub(favs),
          ),
        ],
      ),
    );
  }

  Widget _hub(List<Novel> favs) {
    if (_loadingSources) {
      return const Center(child: CircularProgressIndicator());
    }
    return ListView(
      padding: const EdgeInsets.only(bottom: 28),
      children: [
        if (_continuing.isNotEmpty)
          _Rail(
            title: 'Continue reading',
            children: [
              for (final p in _continuing)
                _NovelCard(
                  title: p.novel.title,
                  cover: p.novel.cover,
                  caption: p.chapterName ?? 'Chapter ${p.chapterIndex + 1}',
                  onTap: () => _openNovel(p.novel),
                ),
            ],
          ),
        if (favs.isNotEmpty)
          _Rail(
            title: 'Favourites',
            children: [
              for (final n in favs)
                _NovelCard(
                  title: n.title,
                  cover: n.cover,
                  caption: n.author,
                  onTap: () => _openNovel(n),
                ),
            ],
          ),
        for (final s in _sources.take(widget.sourceId == null ? _railLimit : 1))
          _SourceRail(
            source: s,
            future: _rail(s.id),
            onOpen: _openItem,
            onSeeAll: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => NovelSourceScreen(sourceId: s.id, name: s.name),
              ),
            ),
          ),
        if (_sources.isEmpty)
          Padding(
            padding: const EdgeInsets.all(28),
            child: Text(
              'No novel sources installed yet. Add one from Manage sources.',
              style: AppText.body.copyWith(color: AppColors.textSecondary),
              textAlign: TextAlign.center,
            ),
          ),
      ],
    );
  }
}

/// One source's popular list, with See all.
class _SourceRail extends StatelessWidget {
  const _SourceRail({
    required this.source,
    required this.future,
    required this.onOpen,
    required this.onSeeAll,
  });

  final ({String id, String name}) source;
  final Future<List<MediaItem>> future;
  final ValueChanged<MediaItem> onOpen;
  final VoidCallback onSeeAll;

  @override
  Widget build(BuildContext context) => FutureBuilder<List<MediaItem>>(
    future: future,
    builder: (context, snap) {
      final items = snap.data ?? const <MediaItem>[];
      final done = snap.connectionState == ConnectionState.done;
      // A source that answered with nothing gets no empty header.
      if (done && items.isEmpty) return const SizedBox.shrink();
      return _Rail(
        title: source.name,
        action: done
            ? TextButton(onPressed: onSeeAll, child: const Text('See all'))
            : null,
        children: [
          if (items.isEmpty)
            for (var i = 0; i < 5; i++) const _NovelCard.placeholder()
          else
            for (final item in items)
              _NovelCard(
                title: item.title,
                cover: item.cover,
                onTap: () => onOpen(item),
              ),
        ],
      );
    },
  );
}

class _Rail extends StatelessWidget {
  const _Rail({required this.title, required this.children, this.action});

  final String title;
  final List<Widget> children;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 18, 8, 6),
        child: Row(
          children: [
            Expanded(child: Text(title, style: AppText.headline)),
            ?action,
          ],
        ),
      ),
      SizedBox(
        height: 208,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          itemCount: children.length,
          separatorBuilder: (_, _) => const SizedBox(width: 12),
          itemBuilder: (_, i) => children[i],
        ),
      ),
    ],
  );
}

class _NovelCard extends StatelessWidget {
  const _NovelCard({required this.title, this.cover, this.caption, this.onTap})
    : placeholder = false;

  const _NovelCard.placeholder()
    : title = '',
      cover = null,
      caption = null,
      onTap = null,
      placeholder = true;

  final String title;
  final String? cover;
  final String? caption;
  final VoidCallback? onTap;
  final bool placeholder;

  @override
  Widget build(BuildContext context) {
    if (placeholder) {
      return Container(
        width: 120,
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(10),
        ),
      );
    }
    return PosterCard(
      title: title,
      imageUrl: (cover ?? '').isEmpty ? null : cover,
      cellWidth: 120,
      onTap: onTap,
      tags: [if (caption != null && caption!.isNotEmpty) caption!],
    );
  }
}

class _SearchResults extends StatelessWidget {
  const _SearchResults({required this.results, required this.onOpen});

  final Future<List<NovelHit>>? results;
  final ValueChanged<MediaItem> onOpen;

  @override
  Widget build(BuildContext context) {
    final future = results;
    if (future == null) return const SizedBox.shrink();
    return FutureBuilder<List<NovelHit>>(
      future: future,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        final items = snap.data ?? const <NovelHit>[];
        if (items.isEmpty) {
          return Padding(
            padding: const EdgeInsets.all(28),
            child: Text(
              'Nothing found for that.',
              style: AppText.body.copyWith(color: AppColors.textSecondary),
              textAlign: TextAlign.center,
            ),
          );
        }
        return _NovelGrid(items: items, onOpen: onOpen, showSourceCount: true);
      },
    );
  }
}

class _NovelGrid extends StatelessWidget {
  const _NovelGrid({
    required this.items,
    required this.onOpen,
    this.scroll,
    this.showSourceCount = false,
  });

  final List<NovelHit> items;
  final ValueChanged<MediaItem> onOpen;
  final ScrollController? scroll;

  /// Search results only: a card that stands for several sites says how many.
  final bool showSourceCount;

  @override
  Widget build(BuildContext context) => GridView.builder(
    controller: scroll,
    padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
    gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
      maxCrossAxisExtent: 130,
      childAspectRatio: .52,
      crossAxisSpacing: 12,
      mainAxisSpacing: 14,
    ),
    itemCount: items.length,
    itemBuilder: (context, i) => PosterCard(
      title: items[i].item.title,
      imageUrl: items[i].item.cover,
      cellWidth: 130,
      tags: showSourceCount && items[i].several
          ? ['${items[i].sources.length} sources']
          : const [],
      onTap: () => onOpen(items[i].item),
    ),
  );
}

/// One source on its own: Popular and Latest, paged as you scroll.
class NovelSourceScreen extends StatefulWidget {
  const NovelSourceScreen({
    super.key,
    required this.sourceId,
    required this.name,
  });

  final String sourceId;
  final String name;

  @override
  State<NovelSourceScreen> createState() => _NovelSourceScreenState();
}

class _NovelSourceScreenState extends State<NovelSourceScreen> {
  final _scroll = ScrollController();
  final _items = <MediaItem>[];
  bool _latest = false;
  bool _loading = false;
  bool _done = false;
  int _page = 0;

  SourceRepository get _repo => GetIt.instance<SourceRepository>();

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (_scroll.position.extentAfter < 900) _loadMore();
    });
    _loadMore();
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _flip(bool latest) {
    if (_latest == latest) return;
    setState(() {
      _latest = latest;
      _items.clear();
      _page = 0;
      _done = false;
    });
    _loadMore();
  }

  Future<void> _loadMore() async {
    if (_loading || _done) return;
    setState(() => _loading = true);
    final page = _page + 1;
    final more = await _repo.browseMore(
      BrowseMore(
        sourceId: widget.sourceId,
        kind: _latest ? 'lnr_latest' : 'lnr_popular',
      ),
      page,
    );
    if (!mounted) return;
    setState(() {
      _page = page;
      _loading = false;
      _done = more.isEmpty;
      final seen = _items.map((e) => e.id).toSet();
      _items.addAll(more.where((e) => seen.add(e.id)));
    });
  }

  Future<void> _openFilters() async {
    final changed = await NovelFilterSheet.show(
      context,
      sourceId: widget.sourceId,
      name: widget.name,
    );
    if (!changed || !mounted) return;
    setState(() {
      _items.clear();
      _page = 0;
      _done = false;
    });
    await _loadMore();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(widget.name, style: AppText.title),
      actions: [
        IconButton(
          tooltip: 'Filters',
          icon: Icon(
            NovelFilterStore.anySet(widget.sourceId)
                ? Icons.filter_alt_rounded
                : Icons.filter_alt_outlined,
          ),
          onPressed: _openFilters,
        ),
      ],
      bottom: PreferredSize(
        preferredSize: const Size.fromHeight(52),
        child: Row(
          children: [
            for (final (label, latest) in [
              ('Popular', false),
              ('Latest', true),
            ])
              Padding(
                padding: const EdgeInsets.only(left: 12, bottom: 10),
                child: ChoiceChip(
                  label: Text(label),
                  selected: _latest == latest,
                  onSelected: (_) => _flip(latest),
                ),
              ),
          ],
        ),
      ),
    ),
    body: _items.isEmpty
        ? (_loading
              ? const Center(child: CircularProgressIndicator())
              : const Center(child: Text('Nothing here yet.')))
        : NotificationListener<ScrollNotification>(
            child: _NovelGrid(
              items: [
                for (final item in _items)
                  NovelHit(item: item, sources: [item.sourceId]),
              ],
              scroll: _scroll,
              onOpen: (item) =>
                  Navigator.of(context).push(DetailScreen.route(item)),
            ),
          ),
  );
}
