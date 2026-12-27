import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/di/injector.dart';
import '../../core/live/xtream_api.dart';
import '../../core/models/episode.dart';
import '../../core/models/video_source.dart';
import '../../core/playback/resume_store.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../player/player_screen.dart';

/// One Xtream portal, browsed the way a subscription is meant to be read: its
/// live channels as a list, and its films and series as poster grids, each
/// under the panel's own categories, with the panel's own artwork, plot, year
/// and rating. Tapping a film or an episode opens it in the app's player
/// straight from the panel's URL — no catalogue, no scrapers, no search.
///
/// The panel is a third-party HTTP service, so everything here is tolerant:
/// a category list that fails leaves "All", a poster that 404s leaves text,
/// and a series whose seasons the panel won't answer says so instead of
/// throwing.
class PortalBrowserScreen extends StatefulWidget {
  const PortalBrowserScreen({super.key, required this.account});

  final XtreamAccount account;

  static Route<void> route(XtreamAccount account) => MaterialPageRoute<void>(
    builder: (_) => PortalBrowserScreen(account: account),
  );

  @override
  State<PortalBrowserScreen> createState() => _PortalBrowserScreenState();
}

class _PortalBrowserScreenState extends State<PortalBrowserScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(length: 3, vsync: this);
  XtreamApi? _api;

  // Per section: the panel's categories, the open one, and the titles read so
  // far. Kept per tab so switching tabs does not re-read a 100k-title panel.
  final Map<XtreamKind, List<XtreamCategory>> _categories = {};
  final Map<XtreamKind, String> _openCategory = {};
  final Map<XtreamKind, List<XtreamStream>> _streams = {};
  final Map<XtreamKind, bool> _loading = {};
  final Map<XtreamKind, String?> _error = {};

  final _search = TextEditingController();
  String _query = '';

  static const _allId = '';

  @override
  void initState() {
    super.initState();
    _api = sl.isRegistered<XtreamApi>() ? sl<XtreamApi>() : null;
    _tabs.addListener(() {
      if (_tabs.indexIsChanging) return;
      setState(() => _query = '');
      _search.clear();
      final kind = _kindOf(_tabs.index);
      if (!_streams.containsKey(kind) && !(_loading[kind] ?? false)) {
        unawaited(_load(kind));
      }
    });
    unawaited(_load(XtreamKind.live));
  }

  @override
  void dispose() {
    _tabs.dispose();
    _search.dispose();
    super.dispose();
  }

  XtreamKind _kindOf(int tab) => switch (tab) {
    1 => XtreamKind.vod,
    2 => XtreamKind.series,
    _ => XtreamKind.live,
  };

  XtreamKind get _kind => _kindOf(_tabs.index);

  Future<void> _load(XtreamKind kind) async {
    final api = _api;
    if (api == null) {
      setState(() => _error[kind] = 'The Xtream client is not available');
      return;
    }
    setState(() {
      _loading[kind] = true;
      _error[kind] = null;
    });
    try {
      final categories = await api.categories(widget.account, kind);
      final open = _openCategory[kind] ?? _allId;
      final streams = await api.streams(
        widget.account,
        kind,
        categoryId: open.isEmpty ? null : open,
      );
      if (!mounted) return;
      setState(() {
        _categories[kind] = categories;
        _openCategory[kind] = open;
        _streams[kind] = streams;
        _loading[kind] = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading[kind] = false;
        _error[kind] = '$e';
      });
    }
  }

  Future<void> _selectCategory(XtreamKind kind, String id) async {
    setState(() => _openCategory[kind] = id);
    _streams.remove(kind);
    await _load(kind);
  }

  List<XtreamStream> get _visible {
    final all = _streams[_kind] ?? const <XtreamStream>[];
    if (_query.isEmpty) return all;
    final q = _query.toLowerCase();
    return [
      for (final s in all)
        if (s.name.toLowerCase().contains(q)) s,
    ];
  }

  // ── Playing ───────────────────────────────────────────────────────────────

  /// Opens a URL the panel gave us in the app's own player. The panel serves
  /// both films and episodes as a plain file URL, so this is the same path an
  /// imported channel takes: one episode, one source, no resolver to run.
  Future<void> _play({
    required String url,
    required String title,
    String cover = '',
    String? plot,
  }) async {
    if (!mounted) return;
    final episode = Episode(id: url, title: title, url: url);
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PlayerScreen(
          sourceId: 'xtream-portal',
          episodes: [episode],
          startIndex: 0,
          resume: sl<ResumeStore>(),
          resolveSources: (_) async => [
            VideoSource(
              url: url,
              quality: 'Portal',
              label: title,
              container: url.contains('.m3u8')
                  ? SourceContainer.hls
                  : SourceContainer.unknown,
            ),
          ],
          showTitle: title,
          showDescription: plot,
          cover: cover.isEmpty ? null : cover,
        ),
      ),
    );
  }

  Future<void> _openSeries(XtreamStream series) async {
    final api = _api;
    if (api == null) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => _SeriesScreen(
          account: widget.account,
          api: api,
          series: series,
          onPlay: (episode, info) => _play(
            url: '${widget.account.host}/series/${widget.account.username}/'
                '${widget.account.password}/${episode.id}.'
                '${episode.container.isEmpty ? 'mp4' : episode.container}',
            title: '${series.name} · ${episode.label}',
            cover: info.cover.isEmpty ? series.icon : info.cover,
            plot: episode.plot.isEmpty ? info.plot : episode.plot,
          ),
        ),
      ),
    );
  }

  // ── Layout ────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final kind = _kind;
    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        backgroundColor: AppColors.bg,
        title: Text(widget.account.displayName),
        bottom: TabBar(
          controller: _tabs,
          isScrollable: true,
          tabAlignment: TabAlignment.start,
          tabs: const [
            Tab(icon: Icon(Icons.live_tv_outlined), text: 'Live'),
            Tab(icon: Icon(Icons.movie_outlined), text: 'Movies'),
            Tab(icon: Icon(Icons.video_library_outlined), text: 'Series'),
          ],
        ),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: TextField(
              controller: _search,
              style: AppText.body,
              decoration: InputDecoration(
                hintText: switch (kind) {
                  XtreamKind.live => 'Find a channel',
                  XtreamKind.vod => 'Find a film',
                  XtreamKind.series => 'Find a series',
                },
                prefixIcon: const Icon(Icons.search_rounded, size: 20),
                isDense: true,
                filled: true,
                fillColor: AppColors.surface,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
              ),
              onChanged: (v) => setState(() => _query = v.trim()),
            ),
          ),
          _categoryBar(kind),
          Expanded(child: _body(kind)),
        ],
      ),
    );
  }

  Widget _categoryBar(XtreamKind kind) {
    final categories = _categories[kind] ?? const <XtreamCategory>[];
    final open = _openCategory[kind] ?? _allId;
    return SizedBox(
      height: 44,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        children: [
          _chip('All', open == _allId, () => _selectCategory(kind, _allId)),
          for (final c in categories)
            _chip(c.name, open == c.id, () => _selectCategory(kind, c.id)),
        ],
      ),
    );
  }

  Widget _chip(String label, bool active, VoidCallback onTap) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
    child: ChoiceChip(
      label: Text(label, style: AppText.caption),
      selected: active,
      onSelected: (_) => onTap(),
      showCheckmark: false,
    ),
  );

  Widget _body(XtreamKind kind) {
    if (_loading[kind] == true && !_streams.containsKey(kind)) {
      return const Center(child: CircularProgressIndicator());
    }
    final error = _error[kind];
    if (error != null && error.isNotEmpty && !_streams.containsKey(kind)) {
      return _Message(
        icon: Icons.cloud_off_rounded,
        text: 'The panel did not answer.\n$error',
        actionLabel: 'Try again',
        onAction: () => _load(kind),
      );
    }
    final items = _visible;
    if (items.isEmpty) {
      return _Message(
        icon: Icons.search_off_rounded,
        text: _query.isEmpty
            ? 'Nothing in this category.'
            : 'Nothing matching “$_query”.',
      );
    }
    return kind == XtreamKind.live ? _channelList(items) : _posterGrid(items);
  }

  Widget _channelList(List<XtreamStream> items) => ListView.builder(
    padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
    itemCount: items.length,
    itemBuilder: (context, i) {
      final channel = items[i];
      return ListTile(
        contentPadding: EdgeInsets.zero,
        leading: _logo(channel.icon, const Size(40, 40), radius: 8),
        title: Text(channel.name, style: AppText.body, maxLines: 1),
        subtitle: Text(
          [
            if (channel.categoryId.isNotEmpty) 'Category ${channel.categoryId}',
            if (channel.epgChannelId.isNotEmpty) 'EPG',
          ].join(' · '),
          style: AppText.caption.copyWith(color: AppColors.textSecondary),
          maxLines: 1,
        ),
        onTap: () => _play(
          url: (_api?.liveUrl(widget.account, channel) ?? ''),
          title: channel.name,
          cover: channel.icon,
        ),
      );
    },
  );

  Widget _posterGrid(List<XtreamStream> items) {
    final kind = _kind;
    return GridView.builder(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 132,
        childAspectRatio: 0.52,
        crossAxisSpacing: 12,
        mainAxisSpacing: 16,
      ),
      itemCount: items.length,
      itemBuilder: (context, i) {
        final item = items[i];
        return InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: () {
            HapticFeedback.selectionClick();
            if (kind == XtreamKind.series) {
              unawaited(_openSeries(item));
            } else {
              unawaited(
                _play(
                  url: _api?.vodUrl(widget.account, item) ?? '',
                  title: item.name,
                  cover: item.icon,
                  plot: item.plot.isEmpty ? null : item.plot,
                ),
              );
            }
          },
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: _logo(
                    item.icon,
                    const Size(double.infinity, double.infinity),
                    radius: 10,
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                item.name,
                style: AppText.caption,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              if (item.year.isNotEmpty || item.rating.isNotEmpty)
                Text(
                  [item.year, item.rating].where((v) => v.isNotEmpty).join(' · '),
                  style: AppText.caption.copyWith(
                    color: AppColors.textTertiary,
                    fontSize: 11,
                  ),
                  maxLines: 1,
                ),
            ],
          ),
        );
      },
    );
  }

  /// A poster or a channel logo, with the panel's placeholder when it has
  /// none or the URL is dead: a panel's artwork is not ours to trust.
  Widget _logo(String url, Size size, {double radius = 8}) {
    final fallback = ColoredBox(
      color: AppColors.surface,
      child: Center(
        child: Icon(
          Icons.movie_outlined,
          size: 20,
          color: AppColors.textTertiary,
        ),
      ),
    );
    final child = url.isEmpty
        ? fallback
        : CachedNetworkImage(
            imageUrl: url,
            fit: BoxFit.cover,
            fadeInDuration: const Duration(milliseconds: 120),
            placeholder: (_, _) => ColoredBox(color: AppColors.surface),
            errorWidget: (_, _, _) => fallback,
          );
    return SizedBox(width: size.width, height: size.height, child: child);
  }
}

/// One series: its seasons as chips, its episodes under the open one.
class _SeriesScreen extends StatefulWidget {
  const _SeriesScreen({
    required this.account,
    required this.api,
    required this.series,
    required this.onPlay,
  });

  final XtreamAccount account;
  final XtreamApi api;
  final XtreamStream series;
  final void Function(XtreamEpisode episode, XtreamSeriesInfo info) onPlay;

  @override
  State<_SeriesScreen> createState() => _SeriesScreenState();
}

class _SeriesScreenState extends State<_SeriesScreen> {
  XtreamSeriesInfo? _info;
  String? _error;
  int _season = 0;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final info = await widget.api.seriesInfo(widget.account, widget.series.id);
      if (!mounted) return;
      setState(() {
        _info = info;
        _season = info.seasons.isEmpty ? 0 : info.seasons.first.number;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = '$e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final info = _info;
    final season = info == null || info.seasons.isEmpty
        ? null
        : info.seasons.firstWhere(
            (s) => s.number == _season,
            orElse: () => info.seasons.first,
          );
    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        backgroundColor: AppColors.bg,
        title: Text(widget.series.name, maxLines: 1),
      ),
      body: Builder(
        builder: (context) {
          if (_error != null) {
            return _Message(
              icon: Icons.cloud_off_rounded,
              text: 'The panel did not answer.\n$_error',
              actionLabel: 'Try again',
              onAction: _load,
            );
          }
          if (info == null) {
            return const Center(child: CircularProgressIndicator());
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: CachedNetworkImage(
                        imageUrl: info.cover.isEmpty
                            ? widget.series.icon
                            : info.cover,
                        width: 68,
                        height: 96,
                        fit: BoxFit.cover,
                        errorWidget: (_, _, _) => SizedBox(
                          width: 68,
                          height: 96,
                          child: ColoredBox(color: AppColors.surface),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (info.plot.isNotEmpty)
                            Text(
                              info.plot,
                              style: AppText.caption.copyWith(
                                color: AppColors.textSecondary,
                              ),
                              maxLines: 4,
                              overflow: TextOverflow.ellipsis,
                            ),
                          if (widget.series.year.isNotEmpty ||
                              widget.series.rating.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 6),
                              child: Text(
                                [
                                  widget.series.year,
                                  widget.series.rating,
                                ].where((v) => v.isNotEmpty).join(' · '),
                                style: AppText.caption.copyWith(
                                  color: AppColors.textTertiary,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              if (info.seasons.isEmpty)
                const Expanded(
                  child: _Message(
                    icon: Icons.video_library_outlined,
                    text: 'The panel lists no episodes for this series.',
                  ),
                )
              else ...[
                SizedBox(
                  height: 44,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    children: [
                      for (final s in info.seasons)
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 6,
                          ),
                          child: ChoiceChip(
                            label: Text(
                              'Season ${s.number}',
                              style: AppText.caption,
                            ),
                            selected: s.number == _season,
                            showCheckmark: false,
                            onSelected: (_) =>
                                setState(() => _season = s.number),
                          ),
                        ),
                    ],
                  ),
                ),
                Expanded(
                  child: ListView.builder(
                    padding: const EdgeInsets.fromLTRB(8, 0, 8, 24),
                    itemCount: season?.episodes.length ?? 0,
                    itemBuilder: (context, i) {
                      final episode = season!.episodes[i];
                      return ListTile(
                        title: Text(
                          episode.label,
                          style: AppText.body,
                          maxLines: 1,
                        ),
                        subtitle: episode.plot.isEmpty
                            ? (episode.duration.isEmpty
                                  ? null
                                  : Text(episode.duration))
                            : Text(
                                episode.plot,
                                style: AppText.caption.copyWith(
                                  color: AppColors.textSecondary,
                                ),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                        trailing: const Icon(Icons.play_arrow_rounded),
                        onTap: () => widget.onPlay(episode, info),
                      );
                    },
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({
    required this.icon,
    required this.text,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String text;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 40, color: AppColors.textTertiary),
          const SizedBox(height: 12),
          Text(
            text,
            textAlign: TextAlign.center,
            style: AppText.caption.copyWith(color: AppColors.textSecondary),
          ),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: 16),
            FilledButton.tonal(
              onPressed: onAction,
              child: Text(actionLabel!),
            ),
          ],
        ],
      ),
    ),
  );
}
