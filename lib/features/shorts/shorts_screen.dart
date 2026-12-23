import 'dart:async';
import 'dart:math';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/app_config.dart';
import '../../core/comments/episode_comments_service.dart';
import '../../core/di/injector.dart';
import '../../core/models/episode.dart';
import '../../core/models/episode_title.dart';
import '../../core/models/media_detail.dart' show MediaStatus;
import '../../core/models/media_item.dart';
import '../../core/models/provider_info.dart';
import '../../core/playback/my_list.dart';
import '../../core/repository/source_repository.dart';
import '../../core/share/my_referral_code.dart';
import '../../core/share/share_link.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../core/ui/dock_visibility.dart';
import '../../core/ui/route_observer.dart';
import '../../core/ui/states.dart';
import '../../l10n/l10n.dart';
import '../detail/detail_screen.dart';
import '../home/provider_browse_route.dart' show isProviderExtensionUrl;
import '../player/episode_comments_sheet.dart';
import '../player/mpv_player_pool.dart';

/// A vertical, swipeable feed of what the app's own sources are offering —
/// the "Shorts" destination.
///
/// The app installs its sources itself (see `bundled_pack.dart`), so this
/// screen never asks the user to pick one: it gathers rows from every
/// operational video source already installed and lays them out as a
/// full-bleed vertical feed, one title per swipe.
///
/// The ACTIVE page resolves its first playable episode's stream and plays it
/// inline, muted and looping, TikTok-style. That is best-effort: a title whose
/// stream can't be resolved (or a source that is slow, or a test with no
/// player pool registered) still shows its art and stays tappable, and tapping
/// opens the title's Detail — the same path Home and search use, where the
/// real playback is resolved with the full player. So the feed is a preview,
/// never a second, drifting playback path.
class ShortsScreen extends StatefulWidget {
  const ShortsScreen({super.key, this.active = true, this.prewarm = false});

  /// Whether this destination is the one on screen.
  ///
  /// The dock keeps every tab mounted (an [IndexedStack]), so without this the
  /// feed would gather its rows and autoplay its previews while the user is
  /// looking at Home. Defaults to true so a direct pump — the tests, or any
  /// host that shows Shorts on its own — behaves as before.
  final bool active;

  /// Whether to gather the feed while the destination is still off-screen.
  ///
  /// A docked tab that is not selected builds with [active] false and, by
  /// default, does no work at all. The shell sets this true so the Shorts feed
  /// is already gathered — and its first pages already resolved — by the time
  /// the user taps the tab, which is what makes the first swipe play instead of
  /// spin. Playback never starts early: a page still only opens its player when
  /// it is the visible one, so this warms data, not decoders.
  final bool prewarm;

  @override
  State<ShortsScreen> createState() => _ShortsScreenState();
}

/// The one thing a page needs to play its preview: a direct stream URL and the
/// headers it wants. Null when nothing could be resolved.
class _VideoFeedSource {
  const _VideoFeedSource({
    required this.url,
    this.headers,
    this.episode,
    this.episodes = const [],
  });

  final String url;
  final Map<String, String>? headers;

  /// The episode this preview came from, so the comment thread and the
  /// "Episode N" label name the same thing the player will.
  final Episode? episode;

  /// Every episode the title offers, so the read-out button can open the
  /// episode grid and a tap can jump straight to another part. Empty for a
  /// source that returned no episode list at all.
  final List<Episode> episodes;
}

class _ShortsScreenState extends State<ShortsScreen> {
  /// How many sources to pull a feed from, and how long each may take. The
  /// feed must open quickly even if a source is slow, so the first rows in
  /// win and the rest are dropped rather than holding the screen.
  static const int _maxSources = 6;
  static const Duration _perSourceTimeout = Duration(seconds: 8);

  final _pageController = PageController();

  bool _loading = true;
  bool _loadStarted = false;
  List<MediaItem> _items = const [];
  int _index = 0;

  /// The whole gathered feed before paging: [_items] starts as a shuffled copy
  /// of it and [_appendMore] keeps drawing shuffled batches from it, so the
  /// feed never repeats the same drama back-to-back and never runs out.
  List<MediaItem> _pool = const [];

  /// Guards [_appendMore] against re-entering while a batch is being built.
  bool _appending = false;

  /// How many pages [_appendMore] adds each time the feed nears its end, and
  /// how many shuffled passes it may make through the pool to find that many
  /// unseen items. Bounded so a small pool simply stops instead of spinning.
  static const int _appendBatch = 12;
  static const int _maxAppendPasses = 4;

  /// The source ids the last gather walked. A docked tab warms at boot, but
  /// providers finish loading on their own schedule, so the first gather can
  /// run before any source is installed and come back empty. Re-gathering when
  /// the tab is opened AND the source set has grown turns that empty warm into
  /// a populated feed instead of a permanently blank tab.
  List<String> _gatheredFrom = const [];

  /// Resolved stream per item, keyed by `sourceId:id`, so a page that has
  /// already been warmed reuses its source instead of resolving again. The
  /// value is the in-flight future, so a prefetch and the page's own ask share
  /// one lookup rather than racing two.
  final Map<String, Future<_VideoFeedSource?>> _resolved = {};

  /// How many leading pages to resolve a stream for in the background once the
  /// feed is known, so the first swipes are instant. Kept small: each entry
  /// costs a provider round-trip, and the point is to cover the opening, not
  /// the whole feed.
  static const int _prefetchCount = 3;

  /// Sound is on from the first page — a feed that opens silent reads as
  /// broken. Tapping the video toggles it, and the choice is remembered across
  /// pages, like TikTok.
  bool _muted = false;

  @override
  void initState() {
    super.initState();
    // Gather when the destination is on screen, or when the host asked for it
    // to be warmed ahead of the tap. The dock mounts every tab, and a hidden
    // Shorts tab that was not asked to prewarm must not start fetching.
    if (widget.active || widget.prewarm) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _load());
    }
    // The boot race: this tab warms before the JS providers finish loading, so
    // the first gather can walk an empty source set and leave the feed blank.
    // Re-gather the moment the source set is populated, so a tab the user has
    // not tapped yet is already full by the time they do.
    sourcesRevision.addListener(_onSourcesChanged);
  }

  void _onSourcesChanged() {
    if (!mounted || !(widget.active || widget.prewarm)) return;
    if (_shouldRetry) _load();
  }

  @override
  void didUpdateWidget(covariant ShortsScreen old) {
    super.didUpdateWidget(old);
    // Leaving the destination rebuilds so the live page tears its preview down
    // (pages read [widget.active]); coming back gathers the feed if it was
    // never started, and the visible page resumes on its own.
    if (!widget.active && old.active) {
      setState(() {});
    } else if (widget.active || widget.prewarm) {
      // Coming into view, or still warming: gather if it was never started, or
      // retry when the earlier gather found no sources — a docked tab can warm
      // before provider load finishes, and an empty feed there must not stick.
      if (!_loadStarted || _shouldRetry) {
        _load();
      }
    }
  }

  /// True when the last gather came back with nothing while more sources are
  /// installed now than it walked. The boot race: the tab warms before the
  /// providers finish loading, so the first gather sees no sources; the tap
  /// that opens it must re-gather rather than show the empty state forever.
  bool get _shouldRetry {
    if (_items.isNotEmpty || !sl.isRegistered<SourceRepository>()) return false;
    final now = _candidateSourceIds(sl<SourceRepository>());
    return now.isNotEmpty && !_sameIds(now, _gatheredFrom);
  }

  static bool _sameIds(List<String> a, List<String> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  @override
  void dispose() {
    sourcesRevision.removeListener(_onSourcesChanged);
    _pageController.dispose();
    super.dispose();
  }

  /// The short-drama sources installed right now, drama catalogues first.
  ///
  /// The feed is a SHORT-DRAMA surface: "the reels page should be only drama
  /// shorts nothing more, no any other providers should be there". So it draws
  /// from [kShortDramaSourceIds] only — the catalogues built end to end around
  /// serialized short dramas — rather than walking every installed video source
  /// and folding each one's movie/TV home rows in behind the dramas (which is
  /// exactly how feature films leaked into the feed). The order is the config's,
  /// so the leading catalogue is stable and the feed is drama-weighted before
  /// its shuffle. A source that isn't installed is skipped.
  List<String> _candidateSourceIds(SourceRepository repo) {
    return kShortDramaSourceIds
        .where(repo.hasSource)
        .take(_maxSources)
        .toList();
  }

  Future<void> _load() async {
    if (!sl.isRegistered<SourceRepository>()) {
      if (mounted) setState(() => _loading = false);
      return;
    }
    if (mounted) setState(() => _loading = true);
    _loadStarted = true;
    // The SOURCE repository directly, not the Z Mode router: the router's
    // `loadedSources`/`home` follow the metadata toggle, so under Z Mode the
    // feed walked the metadata pseudo-source and filled with AniList/TMDB
    // anime rows instead of the drama catalogues' own rows. Same reasoning as
    // `LiveTvScreen`.
    final repo = sl<SourceRepository>();
    final ids = _candidateSourceIds(repo);
    _gatheredFrom = ids;
    // Walk the sources CONCURRENTLY: gathered one after another, six sources at
    // up to 8s each could hold the feed for the best part of a minute on a slow
    // network — the exact spinner the prewarm exists to avoid. Run in parallel
    // and each row simply arrives whenever its own source answers, in the
    // order [ids] lists them so the drama sources still lead.
    final perSource = await Future.wait([
      for (final id in ids) _gatherFrom(repo, id),
    ]);
    if (!mounted) return;
    final seen = <String>{};
    final gathered = <MediaItem>[];
    for (final rows in perSource) {
      for (final item in rows) {
        if (seen.add('${item.sourceId}:${item.id}')) gathered.add(item);
      }
    }
    // Shuffle the pool so the feed is a discovery surface, not a replay of the
    // first source's rails in the same order every launch — the source rows
    // are near-identical between opens, so an unshuffled feed shows the same
    // dramas at the top forever. The drama sources still lead the gather, so
    // the pool is drama-weighted before the shuffle.
    _pool = _shuffled(gathered);
    setState(() {
      _items = _pool;
      _index = 0;
      _loading = false;
    });
    // Warm the opening pages' streams now, in the background, so the first
    // swipes play instead of resolving on the spot.
    _prefetchLeading();
  }

  /// [items] reordered with a fresh random seed. The pool is the whole feed, so
  /// the shuffle is what keeps two visits from opening on the same dramas.
  List<MediaItem> _shuffled(List<MediaItem> items) {
    final copy = List<MediaItem>.of(items);
    copy.shuffle(Random());
    return copy;
  }

  /// Appends the next batch of the pool when the feed nears its end, so the
  /// swipe never hits a wall. Unseen dramas are drawn first; once the pool is
  /// exhausted it is reshuffled and cycled again, and the same drama is never
  /// appended twice in a row — the endless scroll the feed is for.
  void _appendMore() {
    if (_pool.isEmpty || _appending) return;
    _appending = true;
    final shown = {for (final i in _items) '${i.sourceId}:${i.id}'};
    final batch = <MediaItem>[];
    String? lastKey = _items.isEmpty
        ? null
        : '${_items.last.sourceId}:${_items.last.id}';
    for (
      var pass = 0;
      pass < _maxAppendPasses && batch.length < _appendBatch;
      pass++
    ) {
      final unseenOnly = pass == 0;
      for (final item in _shuffled(_pool)) {
        final key = '${item.sourceId}:${item.id}';
        if (unseenOnly && shown.contains(key)) continue;
        if (key == lastKey) continue;
        batch.add(item);
        shown.add(key);
        lastKey = key;
        if (batch.length >= _appendBatch) break;
      }
    }
    _appending = false;
    if (batch.isEmpty || !mounted) return;
    setState(() => _items = [..._items, ...batch]);
  }

  /// The rows one source contributes to the feed.
  ///
  /// A short-drama catalogue's dedicated `getShorts` feed is used when it has
  /// one — it is dramas and nothing else, which is the whole point of the feed.
  /// Only when that feed is empty do the catalogues whose OWN home rows are
  /// short dramas end to end ([kDramaOnlyHomeSourceIds]) fall back to their home
  /// rows; MovieBox's home is two dozen movie/TV rails, so it is served by
  /// `getShorts` alone and never leaks films into a drama feed. Every item is
  /// run through [_dramaItems], so a reading title or a navigation handle can
  /// never render as a dead poster. Never throws: one slow or dead source must
  /// not sink the feed.
  Future<List<MediaItem>> _gatherFrom(SourceRepository repo, String id) async {
    try {
      final shorts = await repo
          .shorts(sourceId: id)
          .timeout(_perSourceTimeout);
      final items = _dramaItems(shorts);
      if (items.isNotEmpty) return items;
    } catch (_) {
      // Fall through to the home rows.
    }
    if (!kDramaOnlyHomeSourceIds.contains(id)) return const [];
    try {
      final sections = await repo.home(sourceId: id).timeout(_perSourceTimeout);
      return [for (final section in sections) ..._dramaItems(section.items)];
    } catch (_) {
      return const [];
    }
  }

  /// [items] with the rows a vertical drama feed must never show removed: the
  /// reading titles (manga/novel belong in their own readers) and the
  /// provider-extension rows (a `browse:` platform/filter handle or a live
  /// match is navigation, not a short — it carries no episode to resolve, so it
  /// would render as a dead poster).
  List<MediaItem> _dramaItems(List<MediaItem> items) {
    final out = <MediaItem>[];
    for (final item in items) {
      if (item.type == ProviderType.manga ||
          item.type == ProviderType.novel) {
        continue;
      }
      if (isProviderExtensionUrl(item.url)) continue;
      out.add(item);
    }
    return out;
  }

  /// Resolve the first [_prefetchCount] items' streams ahead of time. Each
  /// lookup is memoised in [_resolved], so the page that later becomes visible
  /// finds its stream already in flight (or done) rather than starting over.
  void _prefetchLeading() {
    final n = _items.length < _prefetchCount ? _items.length : _prefetchCount;
    for (var i = 0; i < n; i++) {
      final item = _items[i];
      _resolved.putIfAbsent(
        '${item.sourceId}:${item.id}',
        () => _resolveVideo(item),
      );
    }
  }

  void _open(MediaItem item) {
    Navigator.of(context).push(DetailScreen.route(item));
  }

  /// The stream for [item], resolved once and reused. A page calls this when it
  /// becomes visible; the prefetch calls it too, and whichever is first owns
  /// the lookup — the other awaits the same future.
  Future<_VideoFeedSource?> _resolveCached(MediaItem item) {
    return _resolved.putIfAbsent(
      '${item.sourceId}:${item.id}',
      () => _resolveVideo(item),
    );
  }

  /// Re-resolve [item] from scratch, dropping the memoised result first.
  ///
  /// The retry button on a failed reel has to bypass the cache: the first
  /// attempt stored a null future, and re-awaiting it would hand back the same
  /// failure forever. Clearing the key lets the next resolve hit the source
  /// again — the whole point of a manual retry.
  Future<_VideoFeedSource?> _resolveFresh(MediaItem item) {
    _resolved.remove('${item.sourceId}:${item.id}');
    return _resolveCached(item);
  }

  /// Resolve the first playable stream for [item]'s first available episode.
  /// Best-effort: any failure (no episodes, no mirrors, a slow source) yields
  /// null and the page simply falls back to its poster.
  Future<_VideoFeedSource?> _resolveVideo(MediaItem item) async {
    if (!sl.isRegistered<SourceRepository>()) return null;
    final repo = sl<SourceRepository>();
    try {
      final episodes = await repo
          .episodes(item.url, sourceId: item.sourceId)
          .timeout(_perSourceTimeout);
      if (episodes.isEmpty) return null;
      final ep = episodes.firstWhere(
        (e) => e.available,
        orElse: () => episodes.first,
      );
      final sources = await repo
          .sources(ep.url, sourceId: item.sourceId, fast: true)
          .timeout(_perSourceTimeout);
      if (sources.isEmpty) return null;
      final v = sources.first;
      if (v.url.trim().isEmpty) return null;
      return _VideoFeedSource(
        url: v.url,
        headers: v.headers,
        episode: ep,
        episodes: episodes,
      );
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    // No app bar: the feed is full-bleed, so the first frame reaches the top
    // edge and the reels read as a single immersive surface rather than a
    // screen with a chrome strip. A reload lives on the empty state's action.
    return Scaffold(backgroundColor: Colors.black, body: _body());
  }

  Widget _body() {
    // Off-screen and not warming (a dock tab that isn't showing and wasn't
    // asked to prewarm): drop the whole feed, which disposes the live preview
    // with it. [didUpdateWidget] rebuilds it the moment the destination is
    // selected again — no refetch, the rows stay. A prewarming tab builds it
    // (IndexedStack paints only the selected child) so the opening page can
    // hold its first frame ready.
    if (!widget.active && !widget.prewarm) return const SizedBox.shrink();
    if (_loading) {
      // A preloader shaped like a reel page, not a spinner: the feed is a
      // full-bleed vertical surface, and a spinner in the middle of a black
      // page reads as "broken" for the second it takes the drama sources to
      // answer. The placeholder keeps the page's shape while the prewarm
      // (see [widget.prewarm]) finishes behind it.
      return const _ReelsPreloader();
    }
    if (_items.isEmpty) {
      return EmptyState(
        icon: Icons.bolt_outlined,
        message: context.l10n.noResults,
        actionLabel: context.l10n.tryAgain,
        onAction: _load,
      );
    }
    // While prewarming (built but not yet visible), the page that will be
    // visible on the tap is the one worth decoding, so it holds its frame.
    final warming = widget.prewarm && !widget.active;
    return Stack(
      children: [
        PageView.builder(
          controller: _pageController,
          scrollDirection: Axis.vertical,
          itemCount: _items.length,
          onPageChanged: (i) {
            setState(() => _index = i);
            // Approaching the end: append a fresh shuffled batch behind the
            // pages already seen so the swipe keeps going.
            if (i >= _items.length - _prefetchCount) _appendMore();
          },
          itemBuilder: (context, i) => _ShortPage(
            key: ValueKey('${_items[i].sourceId}:${_items[i].id}'),
            item: _items[i],
            // Only the page in view holds a playing player, so a long feed
            // never keeps a pile of live decoders alive — and while the whole
            // destination is off-screen, no page plays at all. The neighbour
            // pages (and the page that will open, while warming) resolve and
            // hold their first frame, which is what makes the first swipe and
            // the first open land on moving video.
            active: widget.active && i == _index,
            near: widget.active
                ? (i - _index).abs() == 1
                : (warming && i == _index),
            muted: _muted,
            onToggleMute: () => setState(() => _muted = !_muted),
            onOpen: () => _open(_items[i]),
            resolveVideo: () => _resolveCached(_items[i]),
            resolveFresh: () => _resolveFresh(_items[i]),
            pageNumber: i + 1,
            pageCount: _items.length,
          ),
        ),
      ],
    );
  }
}

/// One full-bleed page of the feed: the title's inline preview (or its art),
/// a scrim, its name/source, and a TikTok-style action rail. Tapping the video
/// toggles sound; the rail opens the title's Detail.
class _ShortPage extends StatefulWidget {
  const _ShortPage({
    super.key,
    required this.item,
    required this.active,
    required this.muted,
    required this.onToggleMute,
    required this.onOpen,
    required this.resolveVideo,
    required this.resolveFresh,
    this.near = false,
    this.pageNumber = 1,
    this.pageCount = 1,
  });

  final MediaItem item;
  final bool active;

  /// 1-based position of this page in the feed, and how many pages the feed
  /// currently holds — the read-out button's label. The feed grows as the user
  /// scrolls (see [_ShortsScreenState._appendMore]), so both are passed down
  /// fresh on every rebuild rather than read once.
  final int pageNumber;
  final int pageCount;

  /// True for the pages one step either side of the visible one. They resolve
  /// their stream and hold the first frame paused, so the swipe that brings one
  /// in starts on moving video instead of a spinner. They never play.
  final bool near;
  final bool muted;
  final VoidCallback onToggleMute;
  final VoidCallback onOpen;
  final Future<_VideoFeedSource?> Function() resolveVideo;

  /// Like [resolveVideo] but bypassing the feed's memoised result, so the
  /// retry button re-queries the source instead of replaying the failure.
  final Future<_VideoFeedSource?> Function() resolveFresh;

  @override
  State<_ShortPage> createState() => _ShortPageState();
}

class _ShortPageState extends State<_ShortPage> with RouteAware {
  Player? _player;
  VideoController? _videoController;
  StreamSubscription<bool>? _playingSub;
  StreamSubscription<bool>? _completedSub;
  _VideoFeedSource? _source;
  bool _resolving = false;
  bool _resolved = false;
  bool _saved = false;
  bool _failed = false;

  /// Playback state for the paused affordance. The progress bar reads the
  /// player's position stream directly, so it does not rebuild the video.
  bool _paused = false;

  /// Whether this page should be playing. The visible page sets this true; a
  /// page being warmed, or one the destination has left, sets it false. The
  /// stream open reads it at the instant it opens rather than trusting the flag
  /// it was started with, so a preload the user overtakes with a fast swipe
  /// starts playing instead of holding a paused first frame — the race that
  /// left a page frozen on a still until the next swipe.
  bool _wantPlay = false;

  /// The episode list the read-out button opens, or null while the panel is
  /// closed. Populated from the resolved source the first time the panel is
  /// opened, so the grid shows the real parts of the drama.
  List<Episode>? _episodes;

  /// Where the previewed episode sits in the title's own list. The read-out
  /// shows this instead of the feed position, so a sideways swipe or a pick
  /// from the grid moves the number with the episode.
  int _epIndex = 0;

  /// The episode a pick is switching to, or null. Guards against a second tap
  /// while the first is still resolving.
  bool _switching = false;

  /// Transient "−10s" / "+10s" badge shown after a double-tap seek, fading out
  /// once the jump has landed. Null when no seek is in flight.
  String? _seekFlash;
  Timer? _seekFlashTimer;

  /// Gesture HUD: the value the active drag/long-press is applying — volume,
  /// brightness, playback speed, or a scrub position. Null when idle.
  String? _hud;
  Timer? _hudTimer;

  /// Local playback volume (0–100). Kept separately from the shared mute
  /// toggle so a right-edge drag can pick a level without unmuting the feed.
  double _volume = 100;

  /// Screen brightness as a scrim over the video (0.15–1.0). An app cannot
  /// touch the system backlight, so a reels player dims the frame itself.
  double _brightness = 1;

  /// Playback rate. Held at 2× for the duration of a long press.
  double _speed = 1;

  /// In-flight scrub accumulator and the position a scrub started from.
  double _dragDx = 0;
  Duration _dragSeekStart = Duration.zero;

  /// True while another route (a Detail page opened from the rail) sits on
  /// top. The preview pauses rather than decoding video behind what the user
  /// is actually looking at — the same reason the detail hero watches the
  /// route.
  bool _covered = false;
  ModalRoute<dynamic>? _route;

  @override
  void initState() {
    super.initState();
    _syncSaved();
    if (widget.active) {
      _activate();
    } else if (widget.near) {
      _preload();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (route == _route) return;
    if (_route != null) appRouteObserver.unsubscribe(this);
    _route = route;
    if (route is PageRoute<dynamic>) appRouteObserver.subscribe(this, route);
  }

  @override
  void didPushNext() {
    _covered = true;
    unawaited(_player?.pause());
  }

  @override
  void didPopNext() {
    _covered = false;
    final player = _player;
    if (widget.active && player != null) {
      _wantPlay = true;
      unawaited(player.play());
    }
  }

  @override
  void didUpdateWidget(covariant _ShortPage old) {
    super.didUpdateWidget(old);
    if (widget.active) {
      if (!old.active) {
        // Coming into view: resume a preloaded player, or start one now.
        _activate();
      } else if (widget.muted != old.muted) {
        _applyVolume();
      }
      return;
    }
    // Not the visible page. A neighbour is kept warm (resolved, first frame
    // held, paused); anything further is freed. The page that was visible also
    // lands here when the destination leaves — paused, so no audio plays on
    // behind the tab the user switched to.
    if (widget.near) {
      if (!old.near) _preload();
      _wantPlay = false;
      unawaited(_player?.pause());
    } else if (old.active || old.near) {
      _wantPlay = false;
      _deactivate();
    }
  }

  @override
  void dispose() {
    if (_route != null) appRouteObserver.unsubscribe(this);
    _playingSub?.cancel();
    _completedSub?.cancel();
    _seekFlashTimer?.cancel();
    _hudTimer?.cancel();
    _disposePlayer();
    super.dispose();
  }

  void _syncSaved() {
    if (!sl.isRegistered<MyListStore>()) return;
    _saved = sl<MyListStore>().contains(widget.item);
  }

  /// Resolve the preview and start it playing. A page already warmed by
  /// [_preload] only needs resuming — its player holds the first frame.
  Future<void> _activate() async {
    if (!sl.isRegistered<MpvPlayerPool>()) return;
    _wantPlay = true;
    final existing = _player;
    if (existing != null) {
      _applyVolume();
      unawaited(existing.setRate(_speed));
      unawaited(existing.play());
      return;
    }
    await _resolveAndOpen();
  }

  /// Resolve the preview and open it paused, so the first frame is decoded and
  /// waiting. Never plays: this is a neighbour page, not the visible one.
  Future<void> _preload() async {
    if (!sl.isRegistered<MpvPlayerPool>()) return;
    if (_player != null || _resolving) return;
    await _resolveAndOpen();
  }

  /// The user tapped the play affordance on a page whose automatic resolve
  /// failed. Resolve again from scratch and, when a stream comes back, play it.
  ///
  /// Deliberately a retry, not a tap-to-open: a reel that could not find a
  /// stream is exactly where a manual retry is worth offering, so the tap
  /// re-runs the resolve rather than pushing the Detail page. A second failure
  /// simply restores the affordance — the user can retry again, and the title
  /// itself still opens the full page.
  Future<void> _retryResolve() async {
    if (_resolving || _player != null) return;
    _wantPlay = true;
    setState(() {
      _resolved = false;
      _failed = false;
      _source = null;
    });
    await _resolveAndOpen(widget.resolveFresh);
  }

  /// Resolve [widget.item]'s stream and open a player for it. Whether it starts
  /// playing is read from [_wantPlay] at the moment the stream opens, so a page
  /// the user has already swiped onto plays even if the resolve began as a
  /// preload — see [_startPlayback].
  ///
  /// [resolve] defaults to the memoised [widget.resolveVideo]; the retry passes
  /// [widget.resolveFresh] so a failed first attempt does not replay from the
  /// feed's cache.
  Future<void> _resolveAndOpen([
    Future<_VideoFeedSource?> Function()? resolve,
  ]) async {
    if (_resolving || _player != null) return;
    setState(() {
      _resolving = true;
      _failed = false;
    });
    final source = await (resolve ?? widget.resolveVideo)();
    if (!mounted) return;
    // The page was recycled while the resolve was in flight (the user swiped
    // well past it). Drop the result rather than spinning up a player nothing
    // will show — the resolve is the expensive part and it is already paid for.
    if (!widget.active && !widget.near) {
      setState(() => _resolving = false);
      return;
    }
    if (source == null) {
      setState(() {
        _resolving = false;
        _resolved = true;
        _failed = true;
      });
      return;
    }
    _source = source;
    _epIndex = _episodeIndexOf(source);
    await _startPlayback(source);
    if (!mounted) return;
    setState(() {
      _resolving = false;
      _resolved = true;
    });
  }

  Future<void> _startPlayback(_VideoFeedSource source) async {
    final pool = sl<MpvPlayerPool>();
    final player = pool.acquire(libass: false);
    final controller = VideoController(player);
    _player = player;
    _videoController = controller;
    // Mount the Video widget before opening so media_kit's output exists
    // first; opening into an unmounted texture can sit paused on some engines.
    if (mounted) setState(() {});
    _playingSub = player.stream.playing.listen((playing) {
      if (!mounted || player != _player) return;
      // Drives both the paused affordance and a repaint once the first frame
      // lands (mirroring the detail hero's warm-up), so the card never sits on
      // a stale frame while the decoder spins up.
      if (mounted) setState(() => _paused = !playing);
    });
    // Belt-and-braces loop: restart on completion, covering engines where
    // PlaylistMode.single doesn't auto-restart a single media (same guard the
    // detail hero carries). A reels feed that stops on the last frame reads as
    // broken.
    _completedSub = player.stream.completed.listen((done) {
      if (!done || !mounted || player != _player || !_wantPlay || _covered) {
        return;
      }
      unawaited(player.seek(Duration.zero));
      unawaited(player.play());
    });
    try {
      await player.setVolume(widget.muted ? 0 : _volume);
      await player.setRate(_speed);
      await player.setPlaylistMode(PlaylistMode.single);
      await player.open(
        Media(source.url, httpHeaders: source.headers),
        // Open paused, then play explicitly below — do NOT rely on the autoplay
        // flag alone. Some engines/platforms don't honour open(play:) until a
        // user interaction, which is what left the reel frozen on a still until
        // the next swipe. (The detail hero documents the same engine quirk.)
        play: false,
      );
      if (!mounted || player != _player) return;
      // _wantPlay is re-read HERE, not at entry: a preload the user has since
      // swiped onto has flipped it true and must start now. A page that lost
      // visibility mid-resolve stays paused. If a Detail page was opened while
      // the preview was resolving, don't start decoding behind it — didPopNext
      // resumes.
      if (_wantPlay && !_covered) await player.play();
    } catch (_) {
      if (!mounted) return;
      setState(() => _failed = true);
    }
  }

  void _deactivate() {
    _playingSub?.cancel();
    _playingSub = null;
    _completedSub?.cancel();
    _completedSub = null;
    _disposePlayer();
    if (mounted) setState(() {});
  }

  void _disposePlayer() {
    final player = _player;
    _player = null;
    _videoController = null;
    if (player != null) unawaited(player.dispose());
  }

  void _applyVolume() {
    final player = _player;
    if (player == null) return;
    unawaited(player.setVolume(widget.muted ? 0 : _volume));
  }

  /// Show the gesture HUD. [autoHide] clears it after a moment; a value with no
  /// timeout (a long-press speed, a live drag) is cleared by its own end event.
  void _showHud(String text, {bool autoHide = true}) {
    _hudTimer?.cancel();
    if (mounted) setState(() => _hud = text);
    if (autoHide) {
      _hudTimer = Timer(const Duration(milliseconds: 900), () {
        if (mounted) setState(() => _hud = null);
      });
    }
  }

  void _clearHud() {
    _hudTimer?.cancel();
    if (_hud != null && mounted) setState(() => _hud = null);
  }

  /// Double-tap seek: jump [delta] from the current position, clamped into the
  /// clip, and flash a "±Ns" badge. A no-op until the stream has a duration —
  /// seeking a live preview is meaningless.
  void _seekBy(Duration delta) {
    final player = _player;
    if (player == null) return;
    final duration = player.state.duration;
    if (duration <= Duration.zero) return;
    var target = player.state.position + delta;
    if (target < Duration.zero) target = Duration.zero;
    if (target > duration) target = duration;
    unawaited(player.seek(target));
    setState(() => _seekFlash = delta.isNegative ? '−10s' : '+10s');
    _seekFlashTimer?.cancel();
    _seekFlashTimer = Timer(const Duration(milliseconds: 650), () {
      if (mounted) setState(() => _seekFlash = null);
    });
  }

  void _togglePlay() {
    final player = _player;
    if (player == null) return;
    _wantPlay = _paused;
    unawaited(player.playOrPause());
  }

  /// Single tap: before a preview resolves it opens the title; with a preview
  /// up it resumes a paused page (the "tap doesn't play" complaint), otherwise
  /// toggles sound. The middle third of a double tap does the same play/pause.
  void _onTap() {
    if (_player == null) {
      widget.onOpen();
      return;
    }
    if (_paused) {
      _wantPlay = true;
      unawaited(_player!.play());
      return;
    }
    widget.onToggleMute();
  }

  /// Right/left thirds are the seek zones (the TikTok gesture); the middle
  /// third pauses. The player's own playing stream keeps [_paused] honest, so
  /// this only has to issue the command.
  void _onDoubleTapDown(TapDownDetails details, double width) {
    final player = _player;
    if (player == null) {
      widget.onOpen();
      return;
    }
    final x = details.localPosition.dx;
    if (x < width / 3) {
      _seekBy(const Duration(seconds: -10));
    } else if (x > width * 2 / 3) {
      _seekBy(const Duration(seconds: 10));
    } else {
      _togglePlay();
    }
  }

  // ── Drag gestures ─────────────────────────────────────────────────────────
  // The feed pages vertically, so the full-screen surface only claims the
  // HORIZONTAL axis (scrub) — a vertical drag there is left to the PageView.
  // Brightness/volume live on narrow translucent edge strips instead, so a
  // vertical drag that starts on an edge adjusts a control and one that starts
  // in the middle still pages. Standard reels/YouTube layout.

  void _onScrubStart(DragStartDetails details) {
    _dragDx = 0;
    _dragSeekStart = _player?.state.position ?? Duration.zero;
  }

  void _onScrubUpdate(DragUpdateDetails details, double width) {
    _dragDx += details.delta.dx;
    // On a show the sideways gesture pages the episode list instead, and the
    // decision is made on release — scrubbing a preview mid-swipe would fight
    // the page turn.
    if (_pageableEpisodes) return;
    final player = _player;
    if (player == null) return;
    final duration = player.state.duration;
    if (duration <= Duration.zero) return;
    // A full width sweep is a minute of clip; clamp into the clip.
    final target =
        _dragSeekStart + Duration(seconds: (_dragDx / width * 60).round());
    final clamped = target < Duration.zero
        ? Duration.zero
        : (target > duration ? duration : target);
    unawaited(player.seek(clamped));
    _showHud('${_fmt(clamped)} / ${_fmt(duration)}', autoHide: false);
  }

  void _onScrubEnd(DragEndDetails details, double width) {
    if (_pageableEpisodes) {
      final v = details.velocity.pixelsPerSecond.dx;
      final past = width * 0.16;
      if (v <= -280 || _dragDx <= -past) {
        _stepEpisode(1);
      } else if (v >= 280 || _dragDx >= past) {
        _stepEpisode(-1);
      }
      return;
    }
    _clearHud();
  }

  /// Vertical drag on an edge strip: [right] true is volume, false brightness.
  /// Up is more; a 70%-height sweep is the whole range.
  void _onEdgeDragUpdate(
    DragUpdateDetails details,
    double height, {
    required bool right,
  }) {
    final player = _player;
    final frac = -details.delta.dy / (height * 0.7);
    if (right) {
      _volume = (_volume + frac * 100).clamp(0, 100);
      if (player != null) {
        unawaited(player.setVolume(widget.muted ? 0 : _volume));
      }
      _showHud('Volume ${_volume.round()}%', autoHide: false);
    } else {
      _brightness = (_brightness + frac).clamp(0.15, 1.0);
      _showHud('Brightness ${(_brightness * 100).round()}%', autoHide: false);
    }
  }

  // ── Long-press speed ──────────────────────────────────────────────────────
  // Hold to play at 2×, release to return to normal — the reels "watch faster"
  // gesture. Only while a preview is up.

  void _onLongPressStart(LongPressStartDetails details) {
    final player = _player;
    if (player == null) return;
    _speed = 2;
    unawaited(player.setRate(_speed));
    _showHud('2× ▶▶', autoHide: false);
  }

  void _onLongPressEnd(LongPressEndDetails details) {
    final player = _player;
    _speed = 1;
    if (player != null) unawaited(player.setRate(_speed));
    _clearHud();
  }

  static String _fmt(Duration d) {
    final m = d.inMinutes;
    final s = d.inSeconds % 60;
    return '$m:${s.toString().padLeft(2, '0')}';
  }

  Future<void> _toggleSave() async {
    if (!sl.isRegistered<MyListStore>()) return;
    final store = sl<MyListStore>();
    final wasSaved = store.contains(widget.item);
    await store.toggle(widget.item);
    if (!mounted) return;
    setState(() => _saved = !wasSaved);
  }

  Future<void> _share() async {
    final referral = await MyReferralCode.current();
    await SharePlus.instance.share(
      ShareParams(text: ShareLink.shareText(widget.item, referral: referral)),
    );
  }

  void _comments() {
    if (!sl.isRegistered<EpisodeCommentsService>()) return;
    showEpisodeCommentsSheet(
      context,
      sourceId: widget.item.sourceId,
      showId: widget.item.id,
      episodeId: _source?.episode?.id ?? widget.item.id,
      episodeLabel: _source?.episode?.title,
    );
  }

  /// "Episode N · title" for the resolved preview, or null before it resolves
  /// (or when the source gave no episode at all — a bare movie). Shown under
  /// the title so the card names the part that is playing.
  String? get _episodeLabel {
    final ep = _source?.episode;
    if (ep == null) return null;
    return episodeDisplayTitle(ep, number: ep.number?.toInt());
  }

  /// The one muted synopsis line under the episode label: the source's own
  /// description when the listing carried one, else nothing. Trimmed so a
  /// whitespace-only value renders no line.
  String? get _synopsis {
    final d = widget.item.description?.trim();
    return (d == null || d.isEmpty) ? null : d;
  }

  /// Open the episodes grid. The list comes from the resolved source, so a page
  /// whose stream is still resolving opens onto the panel it already has, and
  /// the first open after a resolve shows every part.
  void _openEpisodes() {
    final eps = _source?.episodes ?? const <Episode>[];
    if (eps.isEmpty) return;
    setState(() => _episodes = eps);
  }

  List<Episode> get _eps => _source?.episodes ?? const <Episode>[];

  /// True when sideways should browse the show rather than scrub the clip: a
  /// title with a list worth paging through.
  bool get _pageableEpisodes => _eps.length > 1;

  int _episodeIndexOf(_VideoFeedSource source) {
    final ep = source.episode;
    if (ep == null) return 0;
    final i = source.episodes.indexWhere((e) => e.id == ep.id);
    return i < 0 ? 0 : i;
  }

  /// Move to the neighbouring episode. Same direction as the feed: swiping left
  /// brings the next one in.
  void _stepEpisode(int delta) {
    final eps = _eps;
    if (eps.length < 2 || _switching) return;
    final next = (_epIndex + delta).clamp(0, eps.length - 1);
    if (next == _epIndex) {
      _showHud(delta > 0 ? 'Last episode' : 'First episode');
      return;
    }
    _epIndex = next;
    _showHud('Episode ${next + 1} / ${eps.length}');
    unawaited(_pickEpisode(eps[next]));
  }

  void _closeEpisodes() {
    if (_episodes == null) return;
    setState(() => _episodes = null);
  }

  /// Switch the preview to [episode]'s stream and play it. Best-effort, like
  /// the initial resolve: a failure closes the panel and leaves the current
  /// preview up rather than blanking the page.
  Future<void> _pickEpisode(Episode episode) async {
    if (_switching || !sl.isRegistered<SourceRepository>()) return;
    _switching = true;
    setState(() => _episodes = null);
    try {
      final repo = sl<SourceRepository>();
      final sources = await repo
          .sources(episode.url, sourceId: widget.item.sourceId, fast: true)
          .timeout(const Duration(seconds: 12));
      if (!mounted) return;
      if (sources.isEmpty || sources.first.url.trim().isEmpty) return;
      final v = sources.first;
      final next = _VideoFeedSource(
        url: v.url,
        headers: v.headers,
        episode: episode,
        episodes: _source?.episodes ?? const [],
      );
      _source = next;
      _epIndex = _episodeIndexOf(next);
      // Re-open the player on the new stream. Dispose first so the old decoder
      // is released before the new one opens.
      _playingSub?.cancel();
      _playingSub = null;
      _completedSub?.cancel();
      _completedSub = null;
      _disposePlayer();
      _wantPlay = true;
      await _startPlayback(next);
      if (mounted) setState(() {});
    } catch (_) {
      // Keep the current preview up.
    } finally {
      _switching = false;
    }
  }

  /// The fact pills shown at the very top of the card, at most three: score,
  /// year and quality — the three a viewer scans before the rest. Live state
  /// takes the first slot when present, so a live fixture never loses its
  /// badge to the score. The remaining facts live on the Detail page.
  List<Widget> _topPills(MediaItem item) {
    final pills = <Widget>[];
    void add(String label, {bool live = false}) {
      if (pills.length >= 3) return;
      pills.add(
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 3),
          child: _MetaChip(label: label, live: live),
        ),
      );
    }

    if (item.liveBadge != null && item.liveBadge!.trim().isNotEmpty) {
      add(item.liveBadge!, live: true);
    }
    if (item.score != null && item.score! > 0) {
      add('★ ${(item.score! / 10).toStringAsFixed(1)}');
    }
    if (item.year != null) add('${item.year}');
    if (item.quality != null && item.quality!.trim().isNotEmpty) {
      add(item.quality!);
    }
    if (pills.length < 3) {
      final status = switch (item.status) {
        MediaStatus.ongoing => 'Ongoing',
        MediaStatus.completed => 'Completed',
        MediaStatus.hiatus => 'Hiatus',
        MediaStatus.cancelled => 'Cancelled',
        MediaStatus.unknown || null => null,
      };
      if (status != null) add(status);
    }
    return pills;
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final art = item.banner?.trim().isNotEmpty == true
        ? item.banner!
        : item.cover;
    final controller = _videoController;
    return Stack(
      fit: StackFit.expand,
      children: [
        if (controller != null)
          Video(
            controller: controller,
            // No chrome: the tap surface below owns mute, and a preview has no
            // business showing a scrub bar.
            controls: NoVideoControls,
            fit: BoxFit.cover,
          )
        else if (art != null && art.isNotEmpty)
          CachedNetworkImage(
            imageUrl: art,
            httpHeaders: item.coverHeaders,
            fit: BoxFit.cover,
            placeholder: (_, _) => ColoredBox(color: AppColors.surface),
            errorWidget: (_, _, _) => ColoredBox(color: AppColors.surface),
          )
        else
          ColoredBox(color: AppColors.surface),
        // Brightness scrim: an app cannot dim the panel, so the left-edge drag
        // paints a black veil over the frame instead. Above the video, below
        // every control so the HUD and rail stay legible.
        if (_brightness < 1)
          Positioned.fill(
            child: IgnorePointer(
              child: ColoredBox(
                color: Colors.black.withValues(alpha: 1 - _brightness),
              ),
            ),
          ),
        // Gesture surface. With a preview up it is the TikTok layout: double
        // tap left/right thirds to jump ±10s, double tap the middle to play or
        // pause, single tap resumes a paused page or toggles sound, a long
        // press plays at 2×, and a horizontal drag scrubs. Vertical drags are
        // left to the PageView so the feed still pages; brightness/volume live
        // on the edge strips below. Before a preview resolves, a tap simply
        // opens the title. Sits below the rail so the rail buttons stay
        // independent.
        Positioned.fill(
          child: LayoutBuilder(
            builder: (context, constraints) => GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _onTap,
              onDoubleTapDown: controller != null
                  ? (d) => _onDoubleTapDown(d, constraints.maxWidth)
                  : null,
              onDoubleTap: () {},
              onLongPressStart: controller != null ? _onLongPressStart : null,
              onLongPressEnd: controller != null ? _onLongPressEnd : null,
              onHorizontalDragStart: controller != null ? _onScrubStart : null,
              onHorizontalDragUpdate: controller != null
                  ? (d) => _onScrubUpdate(d, constraints.maxWidth)
                  : null,
              onHorizontalDragEnd: controller != null
                  ? (d) => _onScrubEnd(d, constraints.maxWidth)
                  : null,
            ),
          ),
        ),
        // Edge strips: a vertical drag on the left sets brightness, on the
        // right volume. Kept narrow and translucent so the rail (right) and the
        // vertical pager still get the drags that start away from the edges.
        if (controller != null) ...[
          Positioned(
            left: 0,
            top: 0,
            bottom: 0,
            width: 56,
            child: _EdgeGestureStrip(
              onUpdate: (d, h) => _onEdgeDragUpdate(d, h, right: false),
              onEnd: (_) => _clearHud(),
            ),
          ),
          Positioned(
            right: 0,
            top: 0,
            bottom: 0,
            width: 56,
            child: _EdgeGestureStrip(
              onUpdate: (d, h) => _onEdgeDragUpdate(d, h, right: true),
              onEnd: (_) => _clearHud(),
            ),
          ),
        ],
        if (_resolving && controller == null)
          const Center(
            child: SizedBox(
              width: 28,
              height: 28,
              child: CircularProgressIndicator(strokeWidth: 2.5),
            ),
          ),
        if (_resolved && _failed && controller == null)
          Center(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _retryResolve,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.play_circle_outline_rounded,
                    size: 56,
                    color: Colors.white70,
                  ),
                  const SizedBox(height: 10),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.55),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.refresh_rounded,
                            size: 18,
                            color: Colors.white,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            context.l10n.tapToPlay,
                            style: AppText.body.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        // Transient seek badge, centred like the ±10s feedback every modern
        // reels player shows.
        if (_seekFlash != null)
          Center(
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.55),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 10,
                ),
                child: Text(
                  _seekFlash!,
                  style: AppText.title.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ),
        // Gesture HUD: the value a live drag or long press is applying, centred
        // like every modern player's volume/brightness/speed read-out.
        if (_hud != null)
          Center(
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.6),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 10,
                ),
                child: Text(
                  _hud!,
                  style: AppText.title.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ),
        // Paused affordance: a soft play glyph over the frame so a paused
        // preview reads as paused, not frozen.
        if (controller != null && _paused && _seekFlash == null && _hud == null)
          const Center(
            child: Icon(
              Icons.play_arrow_rounded,
              size: 72,
              color: Colors.white70,
            ),
          ),
        // Bottom-up scrim so the title stays readable over any art or video,
        // and the top-down scrim so the centred pills stay legible over a
        // bright frame. Both are decoration, so they must not eat pointer
        // events: painted above the tap surface and the retry button, a
        // hit-testable scrim would swallow every tap in its band.
        const IgnorePointer(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.center,
                colors: [Colors.black54, Colors.transparent],
              ),
            ),
          ),
        ),
        const IgnorePointer(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.center,
                end: Alignment.bottomCenter,
                colors: [Colors.transparent, Colors.black87],
              ),
            ),
          ),
        ),
        // Top bar: at most THREE fact pills, centred — the score, the year and
        // the quality are what a viewer scans first, and a wall of pills over
        // the art reads as clutter. The rest of the facts ride along in the
        // detail page the title opens.
        if (_topPills(item).isNotEmpty)
          Positioned(
            top: MediaQuery.paddingOf(context).top + 12,
            left: 0,
            right: 0,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: _topPills(item),
            ),
          ),
        // Meta block, lifted clear of the dock so nothing sits under the tab
        // bar: title (the route to the full page), the episode glyph + label,
        // and one muted synopsis line. No volume icon — the tap surface and
        // the right-edge strip already own sound.
        Positioned(
          left: 20,
          right: 84,
          bottom: kDockClearance + 22,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              GestureDetector(
                onTap: widget.onOpen,
                child: Text(
                  item.title,
                  style: AppText.title.copyWith(color: Colors.white),
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              // The episode the preview resolved, named with a film glyph so
              // the card says which part is playing rather than a bare title.
              if (_episodeLabel != null) ...[
                const SizedBox(height: 6),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.movie_outlined,
                      size: 15,
                      color: Colors.white70,
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        _episodeLabel!,
                        style: AppText.caption.copyWith(color: Colors.white70),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ],
              // One muted synopsis line, when the source gave one, so the card
              // says what the drama is and not only its name.
              if (_synopsis != null) ...[
                const SizedBox(height: 6),
                Text(
                  _synopsis!,
                  style: AppText.caption.copyWith(
                    color: Colors.white.withValues(alpha: 0.58),
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ],
          ),
        ),
        // Thin scrub bar lifted above the dock: the reels equivalent of the
        // player's timeline. It reads the position stream itself, so a
        // frame-by-frame tick never rebuilds the video widget above it.
        if (controller != null)
          Positioned(
            left: 0,
            right: 0,
            bottom: kDockClearance + 8,
            child: _FeedProgressBar(player: controller.player),
          ),
        // Action rail, vertically centred and clear of the dock: the read-out
        // button that opens the episode grid, then Save / Comments / Share.
        Positioned(
          right: 10,
          top: 0,
          bottom: kDockClearance,
          child: Center(
            child: _ActionRail(
              saved: _saved,
              pageLabel: _pageableEpisodes
                  ? '${_epIndex + 1} / ${_eps.length}'
                  : '${widget.pageNumber} / ${widget.pageCount}',
              onEpisodes: (_source?.episodes.isNotEmpty ?? false)
                  ? _openEpisodes
                  : null,
              onSave: _toggleSave,
              onComments: _comments,
              onShare: _share,
            ),
          ),
        ),
        // The episodes grid, when open — the read-out button's panel.
        if (_episodes != null)
          _EpisodesSheet(
            episodes: _episodes!,
            currentId: _source?.episode?.id,
            onClose: _closeEpisodes,
            onPick: _pickEpisode,
          ),
      ],
    );
  }
}

/// A hairline scrub bar for the reels page. It listens to the player's own
/// position and duration streams so the surrounding page never rebuilds per
/// frame; only this thin strip repaints.
class _FeedProgressBar extends StatelessWidget {
  const _FeedProgressBar({required this.player});

  final Player player;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<Duration>(
      stream: player.stream.position,
      builder: (context, posSnap) {
        return StreamBuilder<Duration>(
          stream: player.stream.duration,
          builder: (context, durSnap) {
            final position = posSnap.data ?? Duration.zero;
            final duration = durSnap.data ?? Duration.zero;
            final progress = duration.inMilliseconds <= 0
                ? 0.0
                : (position.inMilliseconds / duration.inMilliseconds).clamp(
                    0.0,
                    1.0,
                  );
            return SizedBox(
              height: 3,
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 3,
                backgroundColor: Colors.white.withValues(alpha: 0.18),
                valueColor: AlwaysStoppedAnimation<Color>(AppColors.accent),
              ),
            );
          },
        );
      },
    );
  }
}

/// A narrow, translucent strip down one screen edge that turns a vertical drag
/// into a brightness (left) or volume (right) change. It is kept transparent
/// and out of the way so it never paints over the video; its only job is to
/// claim the vertical drags near the edge, leaving the middle for the pager.
class _EdgeGestureStrip extends StatelessWidget {
  const _EdgeGestureStrip({required this.onUpdate, required this.onEnd});

  final void Function(DragUpdateDetails details, double height) onUpdate;
  final void Function(DragEndDetails details) onEnd;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) => GestureDetector(
        behavior: HitTestBehavior.translucent,
        onVerticalDragUpdate: (d) => onUpdate(d, constraints.maxHeight),
        onVerticalDragEnd: onEnd,
      ),
    );
  }
}

/// A small translucent pill for the fact row on a reels card. [live] tints it
/// with the accent so a live badge reads as live, not as another genre tag.
class _MetaChip extends StatelessWidget {
  const _MetaChip({required this.label, this.live = false});

  final String label;
  final bool live;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: live
            ? AppColors.accent.withValues(alpha: 0.22)
            : Colors.white.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: live
              ? AppColors.accent.withValues(alpha: 0.6)
              : Colors.white.withValues(alpha: 0.14),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        child: Text(
          label,
          style: AppText.caption.copyWith(
            color: live ? AppColors.accent : Colors.white,
            fontWeight: live ? FontWeight.w600 : FontWeight.w500,
          ),
        ),
      ),
    );
  }
}

/// The vertical column down the right edge: the position read-out as a button
/// that opens the episode grid, then Save / Comments / Share. There is no
/// Details button — the title above is the route to the full page.
class _ActionRail extends StatelessWidget {
  const _ActionRail({
    required this.saved,
    required this.pageLabel,
    required this.onEpisodes,
    required this.onSave,
    required this.onComments,
    required this.onShare,
  });

  final bool saved;
  final String pageLabel;

  /// Null until the page's source resolves, or when it returned no episodes —
  /// the read-out still shows, it just isn't a button.
  final VoidCallback? onEpisodes;
  final VoidCallback onSave;
  final VoidCallback onComments;
  final VoidCallback onShare;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _PagerButton(label: pageLabel, onTap: onEpisodes),
        const SizedBox(height: 14),
        _RailButton(
          icon: saved ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
          label: saved ? context.l10n.saved : context.l10n.save,
          onTap: onSave,
        ),
        _RailButton(
          icon: Icons.mode_comment_outlined,
          label: context.l10n.comments,
          onTap: onComments,
        ),
        _RailButton(
          icon: Icons.ios_share_rounded,
          label: context.l10n.share,
          onTap: onShare,
        ),
      ],
    );
  }
}

/// The "1 / 24" read-out, drawn as a pill button: tapping it opens the episode
/// grid. It reads as a control (accent-tinted border when the grid is
/// available) rather than a bare label, which is what the grid tap needs.
class _PagerButton extends StatelessWidget {
  const _PagerButton({required this.label, this.onTap});

  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.55),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: enabled
                ? AppColors.accent.withValues(alpha: 0.7)
                : Colors.white.withValues(alpha: 0.22),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.grid_view_rounded,
                size: 15,
                color: Colors.white,
              ),
              const SizedBox(width: 5),
              Text(
                label,
                style: AppText.caption.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RailButton extends StatelessWidget {
  const _RailButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.45),
                shape: BoxShape.circle,
              ),
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: Icon(icon, color: Colors.white, size: 24),
              ),
            ),
            const SizedBox(height: 4),
            Text(label, style: AppText.caption.copyWith(color: Colors.white70)),
          ],
        ),
      ),
    );
  }
}

/// The episodes grid the read-out button opens: a bottom sheet, 78% tall,
/// showing every part of the drama as a thumbnail card — the number badge, the
/// caption, a check on the parts already seen, and an accent ring + play glyph
/// on the one playing. Tapping a card switches the preview to that episode.
class _EpisodesSheet extends StatelessWidget {
  const _EpisodesSheet({
    required this.episodes,
    required this.currentId,
    required this.onClose,
    required this.onPick,
  });

  final List<Episode> episodes;
  final String? currentId;
  final VoidCallback onClose;
  final void Function(Episode episode) onPick;

  @override
  Widget build(BuildContext context) {
    final currentIndex = currentId == null
        ? -1
        : episodes.indexWhere((e) => e.id == currentId);
    return Positioned(
      left: 0,
      right: 0,
      bottom: 0,
      height: MediaQuery.sizeOf(context).height * 0.78,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: const Color(0xFA0C0C10),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
          border: Border(
            top: BorderSide(color: Colors.white.withValues(alpha: 0.14)),
          ),
        ),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 10, bottom: 4),
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.25),
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 6, 18, 10),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Episodes',
                          style: AppText.title.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${episodes.length} '
                          '${episodes.length == 1 ? 'episode' : 'episodes'}'
                          ' \u00b7 tap a thumbnail to play',
                          style: AppText.caption.copyWith(
                            color: Colors.white54,
                          ),
                        ),
                      ],
                    ),
                  ),
                  InkWell(
                    onTap: onClose,
                    customBorder: const CircleBorder(),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.10),
                        shape: BoxShape.circle,
                      ),
                      child: const Padding(
                        padding: EdgeInsets.all(7),
                        child: Icon(
                          Icons.close_rounded,
                          size: 18,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: GridView.builder(
                padding: const EdgeInsets.fromLTRB(14, 2, 14, 18),
                gridDelegate:
                    const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 3,
                      crossAxisSpacing: 10,
                      mainAxisSpacing: 10,
                      childAspectRatio: 1.6,
                    ),
                itemCount: episodes.length,
                itemBuilder: (context, i) => _EpisodeTile(
                  episode: episodes[i],
                  index: i,
                  current: i == currentIndex,
                  seen: currentIndex >= 0 && i < currentIndex,
                  onTap: () => onPick(episodes[i]),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// One cell of the episodes grid: the episode's own thumbnail (or a
/// deterministic gradient when the source gave none), the number badge, the
/// caption, a check when already seen, and an accent ring + play glyph when it
/// is the part playing.
class _EpisodeTile extends StatelessWidget {
  const _EpisodeTile({
    required this.episode,
    required this.index,
    required this.current,
    required this.seen,
    required this.onTap,
  });

  final Episode episode;
  final int index;
  final bool current;
  final bool seen;
  final VoidCallback onTap;

  /// A stable colour pair per episode, so a source with no thumbnails still
  /// gives each cell a distinct frame instead of a wall of one colour.
  static const List<List<Color>> _palette = [
    [Color(0xFF6D2B3A), Color(0xFF2A1018)],
    [Color(0xFF3A2B6D), Color(0xFF16102A)],
    [Color(0xFF2B6D5A), Color(0xFF102A24)],
    [Color(0xFF6D5A2B), Color(0xFF2A2410)],
    [Color(0xFF5A2B6D), Color(0xFF24102A)],
    [Color(0xFF2B4A6D), Color(0xFF101E2A)],
    [Color(0xFF6D2B2B), Color(0xFF2A1010)],
    [Color(0xFF2B6D3A), Color(0xFF102A16)],
  ];

  @override
  Widget build(BuildContext context) {
    final thumb = episode.thumbnail?.trim();
    final colors = _palette[index % _palette.length];
    final num = episode.number?.toInt();
    final caption = (episode.title.trim().isEmpty || episode.title == episode.id)
        ? (num != null ? 'Episode $num' : 'Episode ${index + 1}')
        : episode.title;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: current
                ? AppColors.accent
                : Colors.white.withValues(alpha: 0.10),
            width: current ? 2 : 1,
          ),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(11),
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (thumb != null && thumb.isNotEmpty)
                CachedNetworkImage(
                  imageUrl: thumb,
                  fit: BoxFit.cover,
                  placeholder: (_, _) => _gradient(colors),
                  errorWidget: (_, _, _) => _gradient(colors),
                )
              else
                _gradient(colors),
              if (seen && !current)
                ColoredBox(color: Colors.black.withValues(alpha: 0.45)),
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.center,
                    end: Alignment.bottomCenter,
                    colors: [Colors.transparent, Colors.black87],
                  ),
                ),
              ),
              Positioned(
                left: 6,
                top: 6,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: current
                        ? AppColors.accent
                        : Colors.black.withValues(alpha: 0.62),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.18),
                    ),
                  ),
                  child: Text(
                    '${num ?? index + 1}',
                    style: AppText.caption.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                      fontSize: 11.5,
                    ),
                  ),
                ),
              ),
              if (seen && !current)
                const Positioned(
                  right: 6,
                  top: 6,
                  child: Icon(
                    Icons.check_circle_rounded,
                    size: 18,
                    color: Colors.white70,
                  ),
                ),
              if (current)
                Center(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: AppColors.accent,
                      shape: BoxShape.circle,
                    ),
                    child: const Padding(
                      padding: EdgeInsets.all(8),
                      child: Icon(
                        Icons.play_arrow_rounded,
                        size: 18,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              Positioned(
                left: 7,
                right: 7,
                bottom: 5,
                child: Text(
                  caption,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.caption.copyWith(
                    color: Colors.white.withValues(
                      alpha: seen && !current ? 0.6 : 0.82,
                    ),
                    fontWeight: FontWeight.w600,
                    fontSize: 10,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _gradient(List<Color> colors) => DecoratedBox(
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: colors,
      ),
    ),
  );
}

/// The Reels feed's preloader: a full-bleed placeholder shaped like one reel
/// page (art block, name strip, action rail) with a single shared shimmer.
///
/// It exists so the page is "fully populated" on mount: the dock prewarms the
/// feed while the tab is off-screen (see [ShortsScreen.prewarm]) and this is
/// what paints in the meantime — the same shape the real page will have, not a
/// spinner floating in a black void.
class _ReelsPreloader extends StatefulWidget {
  const _ReelsPreloader();

  @override
  State<_ReelsPreloader> createState() => _ReelsPreloaderState();
}

class _ReelsPreloaderState extends State<_ReelsPreloader>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (context, _) {
        final shimmer = AppColors.surface2.withValues(
          alpha: 0.18 + 0.12 * _ctrl.value,
        );
        return Stack(
          fit: StackFit.expand,
          children: [
            ColoredBox(color: AppColors.bg),
            Align(
              alignment: Alignment.bottomLeft,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 96, 56),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _bar(shimmer, width: 220, height: 20),
                    const SizedBox(height: 10),
                    _bar(shimmer, width: 140, height: 14),
                  ],
                ),
              ),
            ),
            Align(
              alignment: Alignment.bottomRight,
              child: Padding(
                padding: const EdgeInsets.only(right: 20, bottom: 48),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (var i = 0; i < 4; i++) ...[
                      ClipOval(
                        child: SizedBox(
                          width: 44,
                          height: 44,
                          child: ColoredBox(color: shimmer),
                        ),
                      ),
                      const SizedBox(height: 14),
                    ],
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _bar(Color color, {required double width, required double height}) =>
      ClipRRect(
        borderRadius: BorderRadius.circular(6),
        child: SizedBox(
          width: width,
          height: height,
          child: ColoredBox(color: color),
        ),
      );
}
