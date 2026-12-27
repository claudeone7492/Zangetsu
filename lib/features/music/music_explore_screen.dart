import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../core/music/yt_music.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../l10n/l10n.dart';
import 'music_artist_screen.dart';
import 'music_collection_screen.dart';
import 'music_focus.dart';

/// Charts, new releases and the moods/genres grid, all three of which the
/// engine has parsed since the port (`YtMusic.charts`, `.newReleases`,
/// `.moods`) and none of which had a screen.
class MusicExploreScreen extends StatefulWidget {
  const MusicExploreScreen({
    super.key,
    this.charts,
    this.newReleases,
    this.moods,
    this.moodLoader,
  });

  /// Injected in tests.
  final Future<List<YtShelf>> Function()? charts;
  final Future<List<YtShelf>> Function()? newReleases;
  final Future<List<(String, List<YtMood>)>> Function()? moods;

  /// Opens a mood's shelves; returns them. Injected in tests.
  final Future<List<YtShelf>> Function(YtMood mood)? moodLoader;

  static Route<void> route() =>
      MaterialPageRoute(builder: (_) => const MusicExploreScreen());

  @override
  State<MusicExploreScreen> createState() => _MusicExploreScreenState();
}

class _MusicExploreScreenState extends State<MusicExploreScreen> {
  List<YtShelf>? _charts;
  List<YtShelf>? _new;
  List<(String, List<YtMood>)>? _moods;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final yt = YtMusic.instance;
    try {
      final results = await Future.wait([
        (widget.charts ?? yt.charts)(),
        (widget.newReleases ?? yt.newReleases)(),
        (widget.moods ?? yt.moods)(),
      ]);
      if (!mounted) return;
      setState(() {
        _charts = results[0] as List<YtShelf>;
        _new = results[1] as List<YtShelf>;
        _moods = results[2] as List<(String, List<YtMood>)>;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _failed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.defaultBg,
      appBar: AppBar(
        backgroundColor: AppColors.defaultBg,
        title: Text(context.l10n.musicExplore, style: AppText.title),
      ),
      body: _failed
          ? Center(child: Text(context.l10n.noResults, style: AppText.caption))
          : _charts == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.only(bottom: 24),
              children: [
                if (_moods != null && _moods!.isNotEmpty)
                  _MoodGroups(groups: _moods!, loader: widget.moodLoader),
                for (final shelf in [...?_charts, ...?_new])
                  _ShelfStrip(shelf: shelf),
                if (_charts!.isEmpty &&
                    _new!.isEmpty &&
                    (_moods?.isEmpty ?? true))
                  Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      context.l10n.noResults,
                      style: AppText.caption,
                      textAlign: TextAlign.center,
                    ),
                  ),
              ],
            ),
    );
  }
}

/// One mood or genre, browsed: the shelves YouTube answers that id with.
class MusicShelvesScreen extends StatefulWidget {
  const MusicShelvesScreen({
    super.key,
    required this.title,
    required this.browseId,
    this.params,
    this.load,
  });

  final String title;
  final String browseId;
  final String? params;
  final Future<List<YtShelf>> Function()? load;

  static Route<void> route(YtMood mood) => MaterialPageRoute(
    builder: (_) => MusicShelvesScreen(
      title: mood.title,
      browseId: mood.browseId,
      params: mood.params,
    ),
  );

  @override
  State<MusicShelvesScreen> createState() => _MusicShelvesScreenState();
}

class _MusicShelvesScreenState extends State<MusicShelvesScreen> {
  List<YtShelf>? _shelves;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final shelves =
          await (widget.load ??
              () => YtMusic.instance.shelvesPage(
                widget.browseId,
                params: widget.params,
              ))();
      if (!mounted) return;
      setState(() => _shelves = shelves);
    } catch (_) {
      if (!mounted) return;
      setState(() => _shelves = const []);
    }
  }

  @override
  Widget build(BuildContext context) {
    final shelves = _shelves;
    return Scaffold(
      backgroundColor: AppColors.defaultBg,
      appBar: AppBar(
        backgroundColor: AppColors.defaultBg,
        title: Text(widget.title, style: AppText.title),
      ),
      body: shelves == null
          ? const Center(child: CircularProgressIndicator())
          : shelves.isEmpty
          ? Center(child: Text(context.l10n.noResults, style: AppText.caption))
          : ListView(
              padding: const EdgeInsets.only(bottom: 24),
              children: [for (final s in shelves) _ShelfStrip(shelf: s)],
            ),
    );
  }
}

class _MoodGroups extends StatelessWidget {
  const _MoodGroups({required this.groups, this.loader});

  final List<(String, List<YtMood>)> groups;
  final Future<List<YtShelf>> Function(YtMood mood)? loader;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final (title, moods) in groups) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
            child: Text(title, style: AppText.title.copyWith(fontSize: 15)),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final mood in moods)
                  MusicTap(
                    onTap: () {
                      if (mood.browseId.isEmpty) return;
                      final open = loader;
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => MusicShelvesScreen(
                            title: mood.title,
                            browseId: mood.browseId,
                            params: mood.params,
                            load: open == null ? null : () => open(mood),
                          ),
                        ),
                      );
                    },
                    label: mood.title,
                    radius: 20,
                    child: Chip(
                      label: Text(mood.title, style: AppText.caption),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _ShelfStrip extends StatelessWidget {
  const _ShelfStrip({required this.shelf});

  final YtShelf shelf;

  @override
  Widget build(BuildContext context) {
    if (shelf.items.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 8),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  shelf.title,
                  style: AppText.title.copyWith(fontSize: 15),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (shelf.strapline != null && shelf.strapline!.isNotEmpty)
                Text(shelf.strapline!, style: AppText.caption),
            ],
          ),
        ),
        SizedBox(
          height: 168,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            itemCount: shelf.items.length,
            itemBuilder: (context, i) {
              final item = shelf.items[i];
              return SizedBox(
                width: 132,
                child: MusicTap(
                  // An artist row is a person, not a list: it opens their
                  // page. Anything else is a mix and still opens as one.
                  onTap: () => Navigator.of(context).push(
                    item.kind == YtKind.artist
                        ? MusicArtistScreen.byName(
                            item.title,
                            coverUrl: item.thumb ?? '',
                          )
                        : MusicCollectionScreen.fromYt(item),
                  ),
                  label: item.title,
                  radius: 10,
                  child: Padding(
                    padding: const EdgeInsets.all(4),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _Art(
                          url: item.thumb,
                          round: item.kind == YtKind.artist,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          item.title,
                          style: AppText.body,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (item.subtitle.isNotEmpty)
                          Text(
                            item.subtitle,
                            style: AppText.caption,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _Art extends StatelessWidget {
  const _Art({required this.url, this.round = false});

  final String? url;
  final bool round;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(round ? 60 : 8);
    if (url == null || url!.isEmpty) {
      return ClipRRect(
        borderRadius: radius,
        child: Container(
          width: 124,
          height: 124,
          color: AppColors.surface,
          child: const Icon(Icons.music_note_rounded),
        ),
      );
    }
    return ClipRRect(
      borderRadius: radius,
      child: CachedNetworkImage(
        imageUrl: url!,
        width: 124,
        height: 124,
        fit: BoxFit.cover,
        errorWidget: (_, _, _) => Container(
          width: 124,
          height: 124,
          color: AppColors.surface,
          child: const Icon(Icons.music_note_rounded),
        ),
      ),
    );
  }
}
