import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/zmode/metadata_filters.dart';
import '../../../core/zmode/metadata_provider_prefs.dart';
import '../../../core/di/injector.dart';
import '../../../core/mode/content_mode.dart';
import '../../../core/mode/content_mode_cubit.dart';
import '../../../core/models/home_section.dart';
import '../../../core/catalog/unreleased.dart';
import '../../../core/models/media_item.dart';
import '../../../core/models/provider_info.dart';
import '../../../core/playback/search_history.dart';
import '../../../core/playback/search_prefs.dart';
import '../../../core/playback/search_source_prefs.dart';
import '../../../core/playback/source_health_store.dart';
import '../../../core/repository/catalogue_repository.dart';
import '../../../core/search/title_suggestion_service.dart';
import '../../../core/state/active_source_cubit.dart';
// sourceTypeOf lives with the source picker; search_screen.dart reaches for it
// the same way for its own mode narrowing.
import '../../../core/ui/source_switcher.dart';
import '../../home/provider_browse_route.dart' show isProviderExtensionUrl;
import 'search_event.dart';
import 'search_state.dart';

class SearchBloc extends Bloc<SearchEvent, SearchState> {
  SearchBloc({
    required CatalogueRepository repo,
    required SearchHistory history,
    SearchPrefs? prefs,
    TitleSuggestionService? suggestions,
    this.forceMode,
    this.fixedSourceId,
    this.metadataLanding = false,
  }) : _repo = repo,
       _history = history,
       _prefs = prefs ?? sl<SearchPrefs>(),
       _suggestions = suggestions ?? sl<TitleSuggestionService>(),
       super(
         _restoredState(
           prefs ?? sl<SearchPrefs>(),
         ).copyWith(currentSourceOnly: fixedSourceId == null ? null : true),
       ) {
    on<SearchStarted>(_onStarted);
    on<SearchQueryChanged>(_onQueryChanged);
    on<SearchSuggestionsUpdated>(_onSuggestionsUpdated);
    on<SearchSortChanged>(_onSortChanged);
    on<SearchScopeChanged>(_onScopeChanged);
    on<SearchSourceFilterChanged>(_onSourceFilterChanged);
    on<SearchEcosystemChanged>(_onEcosystemChanged);
    on<SearchContentFilterChanged>(_onContentFilterChanged);
    on<SearchAudioFilterChanged>(_onAudioFilterChanged);
    on<SearchGenreFilterChanged>(_onGenreFilterChanged);
    on<SearchStatusFilterChanged>(_onStatusFilterChanged);
    on<SearchRunRequested>(_onRunRequested);
    on<SearchSubmitted>(_onSubmitted);
    on<SearchSourceFiltersApplied>(_onSourceFiltersApplied);
    on<SearchFilteredBrowseMore>(_onFilteredBrowseMore);
    on<SearchDiscoverRequested>(_onDiscoverRequested);
    on<SearchModeChanged>(_onModeChanged);
    on<SearchRetryRequested>(_onRetryRequested);
    // Results belong to the mode they were fetched in. The Search tab stays
    // alive in the nav shell, so without this a manga search was still on
    // screen after switching to Streaming — stale results from sources this
    // mode doesn't even search. Listening here rather than in the screen means
    // it also holds when the mode is changed from Home and Search is opened
    // afterwards.
    // Guarded: bloc tests construct SearchBloc with explicit deps and never
    // register the cubit, and subscribing unconditionally would blow up at
    // construction before such a test does anything. Production always has it.
    // The same argument one step over: results belong to the PROVIDER they
    // were fetched from, and switching AniList→MAL (or TMDB→Simkl) leaves the
    // Z Mode source id as 'zm' either way — so nothing else on screen would
    // notice that every zm result now came from a different catalogue. Home
    // already reloads on this revision; search kept its stale hits.
    MetadataProviderPrefs.revision.addListener(_onProviderChanged);
    if (sl.isRegistered<ContentModeCubit>()) {
      _modeSub = sl<ContentModeCubit>().stream.listen((_) {
        add(const SearchModeChanged());
      });
    }
  }

  final CatalogueRepository _repo;
  final SearchHistory _history;
  final SearchPrefs _prefs;
  final TitleSuggestionService _suggestions;
  StreamSubscription<ContentMode>? _modeSub;

  /// Overrides [ContentModeCubit.state] for [_modeSources] when set — the
  /// tab a caller opened search from (see `BrowseSourcesScreen`), rather than
  /// whatever the app's global content mode happens to be. Null keeps
  /// today's behaviour byte-identical.
  final ContentMode? forceMode;

  /// Pins a Home Source Catalogue search to its selected source without
  /// changing the app-wide active source or saved search scope.
  final String? fixedSourceId;

  /// True when this bloc backs the metadata (Z Mode) Search landing, whose
  /// idle page renders the catalogue's own rails rather than a single "Top
  /// picks" strip. Set by [SearchScreen] from its derived scope.
  final bool metadataLanding;

  /// Hard cap on one source's search.
  ///
  /// [SourceRepository.searchStatus] never throws and has no timeout of its
  /// own — it inherits whatever the underlying provider's HTTP client does, and
  /// a provider that hangs outright (a stuck native bridge, a Cloudflare WebView
  /// solve that never resolves) simply never answers. Its `respondedSources`
  /// entry is then never written and its skeleton stays on screen forever.
  ///
  /// Sized against Aniyomi/Mihon, which cap one call at `callTimeout(2 minutes)`
  /// on top of 30s connect/read (their `NetworkHelper`). This app never got that
  /// ceiling: the vendored `NetworkHelper` wraps CloudStream's `baseClient`,
  /// which is a bare `OkHttpClient()` — OkHttp's default `callTimeout` is 0, ie.
  /// none. `callTimeout` is set exactly once app-wide, on `downloadClient`. So
  /// nothing bounded a search at all, and a source that hung simply hung.
  ///
  /// 60s sits under their per-call ceiling while leaving a genuinely slow source
  /// room to answer — [SourceHealthStore.slowThreshold] already flags merely-slow
  /// at 4s, and a timeout never marks a source dead, so a source that trips this
  /// is queried in full again on the next search.
  static const Duration sourceTimeout = Duration(seconds: 60);

  /// What a capped-out search returns — shaped like a normal empty result so it
  /// flows through the same outcome handling as any other failure.
  static ({List<MediaItem> items, SourceOutcome outcome}) _timedOut() =>
      (items: const <MediaItem>[], outcome: SourceOutcome.timeout);

  /// [SourceRepository.loadedSources] narrowed to the active content mode (or
  /// [forceMode] when a caller set one), so an all-sources search only fans
  /// out over sources that mode can actually show — a manga search shouldn't
  /// query novel (or anime) sources, and vice versa.
  ///
  /// Mirrors `_modeSources` in `search_screen.dart`, which already narrows the
  /// source *list* the UI offers (with the same [forceMode] override); without
  /// the same narrowing here the bloc searched everything regardless of mode,
  /// so the picker and the results disagreed.
  ///
  /// Every mode narrows, anime included. Anime used to short-circuit to the
  /// unfiltered list — harmless when the only sources were video ones, but once
  /// Mihon (`mihon:`) and LNReader (`lnr:`) became installable it meant an
  /// anime search quietly queried every manga and novel source too, and their
  /// results rendered as ordinary groups. Nothing is lost by filtering here:
  /// `ContentMode.anime.matchesProvider` accepts anime AND movie, and
  /// `sourceTypeOf` types `cs:`/`ani:`/untyped sources as anime, so the only
  /// sources this drops are the manga and novel ones.
  List<({String id, String name})> _modeSources() {
    final mode = forceMode ?? sl<ContentModeCubit>().state;
    return filterSourcesForMode(
      {for (final s in _repo.loadedSources) s.id: s},
      mode,
      (s) => sourceTypeOf(s.id),
    ).values.toList();
  }

  /// Seeds the bloc with the user's remembered filter/sort choices so they
  /// persist across screen opens.
  static SearchState _restoredState(SearchPrefs prefs) {
    final content = SearchContentFilter.values.firstWhere(
      (f) => f.name == prefs.contentFilterName,
      orElse: () => SearchContentFilter.all,
    );
    final sort = SearchSort.values.firstWhere(
      (s) => s.name == prefs.sortName,
      orElse: () => SearchSort.bestMatch,
    );
    // Same fallback pattern migrates an old 'rating' sort name (the enum
    // value no longer exists) straight to bestMatch — nothing else needed.
    final audio = SearchAudioFilter.values.firstWhere(
      (f) => f.name == prefs.audioFilterName,
      orElse: () => SearchAudioFilter.any,
    );
    final statusFilter = SearchStatusFilter.values.firstWhere(
      (f) => f.name == prefs.statusFilterName,
      orElse: () => SearchStatusFilter.any,
    );
    return SearchState(
      contentFilter: content,
      sort: sort,
      audioFilter: audio,
      genreFilter: prefs.genre,
      statusFilter: statusFilter,
      currentSourceOnly: prefs.currentSourceOnly,
    );
  }

  /// The filters the discover grid was last fetched with, so a mode/provider
  /// switch can refetch the same grid against the new catalogue instead of
  /// leaving the landing blank (see [_onModeChanged]). Null until the landing
  /// has issued its first fetch.
  MetaFilters? _lastDiscoverFilters;

  /// Debounce for the LIGHTWEIGHT autocomplete only — never the heavy search.
  Timer? _suggestDebounce;

  /// Bumped per autocomplete fetch so a slow response can't overwrite a newer
  /// query's suggestions.
  int _suggestSeq = 0;

  /// The last query an actual search was run for. When the field text drifts
  /// away from this, we drop back to the suggestion view so typing after a
  /// completed search shows fresh suggestions instead of stale results.
  String _lastRunQuery = '';
  // Bumped on every _runSearch. A run only emits while it's still the latest —
  // so toggling scope (or any re-run) with the SAME query can't let the previous
  // run keep streaming its (e.g. all-sources) results over the new one.
  int _runGen = 0;

  Future<void> _onStarted(
    SearchStarted event,
    Emitter<SearchState> emit,
  ) async {
    if (state.trending.isNotEmpty || state.landingRows.isNotEmpty) return;
    try {
      final sections = await _repo.home(sourceId: fixedSourceId);
      // The idle "Top picks" strip wants real titles, so it takes the first
      // rail that actually holds some. A source's first home row is often
      // navigation, not content — MovieBox leads with a `live:` "Live" rail of
      // channel handles and a `browse:` platform row, and taking that rail
      // verbatim left the strip empty (they are not MediaItems to open as
      // titles) while a dozen real rails sat behind it. Skip any row whose
      // items are provider-extension handles or reading content, and stop at
      // the first title row.
      final items = <MediaItem>[];
      final rows = <HomeSection>[];
      for (final section in sections) {
        final titles = section.items
            .where(
              (i) =>
                  !isProviderExtensionUrl(i.url) &&
                  i.type != ProviderType.manga &&
                  i.type != ProviderType.novel,
            )
            .toList();
        if (titles.isEmpty) continue;
        // The metadata landing renders the whole catalogue Home (Netflix-style
        // rails); a Sources landing keeps only the first title rail as its
        // "Top picks" strip, so leave [rows] empty there.
        if (metadataLanding) {
          rows.add(
            HomeSection(
              title: section.title,
              items: titles.take(20).toList(),
              more: section.more,
            ),
          );
        }
        if (items.isEmpty) items.addAll(titles.take(12));
      }
      emit(state.copyWith(trending: items, landingRows: rows));
    } catch (_) {
      /* trending is best-effort */
    }
  }

  /// Typing ONLY updates the field text and (debounced) fetches lightweight
  /// suggestions. It NEVER starts the multi-source provider search — that runs
  /// only on an explicit [SearchRunRequested] (Enter / icon / suggestion tap).
  void _onQueryChanged(SearchQueryChanged event, Emitter<SearchState> emit) {
    final q = event.query;
    emit(state.copyWith(query: q));
    _suggestDebounce?.cancel();

    final trimmed = q.trim();
    if (trimmed.isEmpty) {
      // Clearing the field returns to the idle screen and drops suggestions.
      emit(
        state.copyWith(
          groups: const [],
          suggestions: const [],
          status: SearchStatus.idle,
          clearError: true,
        ),
      );
      return;
    }

    // History matches are instant; show them immediately. If the field has
    // drifted away from the last-searched query, leave the results view (back
    // to idle) so the suggestion list takes over while typing the next query.
    final historyMatches = _historyMatches(trimmed);
    final driftedFromResults =
        state.status == SearchStatus.success &&
        trimmed.toLowerCase() != _lastRunQuery.toLowerCase();
    emit(
      state.copyWith(
        suggestions: historyMatches,
        status: driftedFromResults ? SearchStatus.idle : null,
        groups: driftedFromResults ? const [] : null,
      ),
    );

    // Then fetch live title autocomplete (one fast call) and merge it in.
    final seq = ++_suggestSeq;
    _suggestDebounce = Timer(const Duration(milliseconds: 250), () async {
      final live = await _suggestions.suggest(trimmed);
      if (isClosed || seq != _suggestSeq) return;
      add(SearchSuggestionsUpdated(_merge(historyMatches, live)));
    });
  }

  void _onSuggestionsUpdated(
    SearchSuggestionsUpdated event,
    Emitter<SearchState> emit,
  ) {
    // Drop suggestions once results are on screen (or the field was cleared).
    if (state.query.trim().isEmpty) return;
    emit(state.copyWith(suggestions: event.suggestions));
  }

  void _onSortChanged(SearchSortChanged event, Emitter<SearchState> emit) {
    emit(state.copyWith(sort: event.sort));
    _prefs.setSortName(event.sort.name);
  }

  /// Flips the search scope (current-source-only vs all sources), persists it,
  /// and re-runs the current query so the new scope takes effect immediately.
  Future<void> _onScopeChanged(
    SearchScopeChanged event,
    Emitter<SearchState> emit,
  ) async {
    if (fixedSourceId != null) return;
    if (event.currentSourceOnly == state.currentSourceOnly) return;
    // Reset the per-source chip — it's meaningless in current-source mode and
    // stale when switching back to all-sources.
    emit(
      state.copyWith(
        currentSourceOnly: event.currentSourceOnly,
        sourceFilter: kAllSources,
        ecosystem: SearchEcosystem.all,
      ),
    );
    _prefs.setCurrentSourceOnly(event.currentSourceOnly);
    if (state.query.trim().isNotEmpty) {
      await _runSearch(state.query.trim(), emit);
    }
  }

  void _onSourceFilterChanged(
    SearchSourceFilterChanged event,
    Emitter<SearchState> emit,
  ) {
    emit(state.copyWith(sourceFilter: event.sourceId));
  }

  /// Switches the ecosystem tab. This is a pure VIEW filter over the loaded
  /// groups (no re-search). Switching tabs can hide the source group the
  /// per-source chip pointed at, so reset that chip to "all sources" — the user
  /// never lands on an empty filtered view.
  void _onEcosystemChanged(
    SearchEcosystemChanged event,
    Emitter<SearchState> emit,
  ) {
    emit(state.copyWith(ecosystem: event.ecosystem, sourceFilter: kAllSources));
  }

  void _onContentFilterChanged(
    SearchContentFilterChanged event,
    Emitter<SearchState> emit,
  ) {
    // Switching content type can hide the active source group; fall back to
    // "All sources" so the user never lands on an empty filtered view.
    emit(
      state.copyWith(contentFilter: event.filter, sourceFilter: kAllSources),
    );
    _prefs.setContentFilterName(event.filter.name);
  }

  void _onAudioFilterChanged(
    SearchAudioFilterChanged event,
    Emitter<SearchState> emit,
  ) {
    // Switching audio can hide the active source group; fall back to "All
    // sources" so the user never lands on an empty filtered view.
    emit(state.copyWith(audioFilter: event.filter, sourceFilter: kAllSources));
    _prefs.setAudioFilterName(event.filter.name);
  }

  void _onGenreFilterChanged(
    SearchGenreFilterChanged event,
    Emitter<SearchState> emit,
  ) {
    emit(
      state.copyWith(
        genreFilter: event.genre,
        clearGenreFilter: event.genre == null,
        sourceFilter: kAllSources,
      ),
    );
    _prefs.setGenre(event.genre);
  }

  void _onStatusFilterChanged(
    SearchStatusFilterChanged event,
    Emitter<SearchState> emit,
  ) {
    // Switching status can hide the active source group; fall back to "All
    // sources" so the user never lands on an empty filtered view.
    emit(state.copyWith(statusFilter: event.filter, sourceFilter: kAllSources));
    _prefs.setStatusFilterName(event.filter.name);
  }

  /// The single entry point for the heavy search. Sets [query] when provided
  /// (suggestion taps), cancels any pending autocomplete, clears suggestions,
  /// and runs the cross-source search.
  Future<void> _onRunRequested(
    SearchRunRequested event,
    Emitter<SearchState> emit,
  ) async {
    _suggestDebounce?.cancel();
    final q = (event.query ?? state.query).trim();
    if (q.isEmpty) return;
    // Reset only the per-search source chip + ecosystem tab — the user's
    // remembered sort and content/audio/genre filters persist across searches
    // (and screen opens); a fresh search always lands on the "All" tab.
    emit(
      state.copyWith(
        query: q,
        suggestions: const [],
        sourceFilter: kAllSources,
        ecosystem: SearchEcosystem.all,
      ),
    );
    await _runSearch(q, emit);
  }

  /// Re-runs the CURRENT query without resetting filters/sort — used by the
  /// filter sheet's Apply and the source picker.
  Future<void> _onSubmitted(
    SearchSubmitted event,
    Emitter<SearchState> emit,
  ) async {
    _suggestDebounce?.cancel();
    final q = state.query.trim();
    if (q.isEmpty) return;
    emit(state.copyWith(suggestions: const []));
    await _runSearch(q, emit);
  }

  /// Searches every selected source concurrently and emits each source's
  /// results as soon as they arrive (fast sources show first; one slow/broken
  /// source never blocks the rest).
  ///
  /// In single-source mode the active source is asked FIRST, and if it comes
  /// back with nothing the run widens to the rest of the mode's sources. The
  /// one-source default is a speed choice, not a claim that the active
  /// catalogue holds every title: a short drama carried only by a drama
  /// catalogue used to read as "no results" while the source holding it was
  /// never asked.
  Future<void> _runSearch(String q, Emitter<SearchState> emit) async {
    final gen = ++_runGen; // this run is superseded once a newer one starts
    _lastRunQuery = q;
    _history.add(q);

    emit(
      state.copyWith(
        status: SearchStatus.loading,
        groups: const [],
        respondedSources: const {},
        failedSources: const {},
        queriedSources: const {},
        clearError: true,
      ),
    );

    // Built on first use: a fixed-source search never needs it, and resolving
    // a type per source is the expensive part of this method.
    List<({String id, String name})>? modeCache;
    List<({String id, String name})> modeSources() => modeCache ??= _modeSources();
    // What this run asks, and what it falls back to when the first answer is
    // empty. In current-source-only mode that's JUST the active Home source
    // (read live, so a later source switch is picked up); in all-sources mode
    // it's every loaded source EXCEPT the ones the user switched off for
    // search (search-only — doesn't affect Home use).
    List<({String id, String name})> sources;
    var widenTo = const <({String id, String name})>[];
    if (fixedSourceId case final id?) {
      sources = _repo.loadedSources.where((source) => source.id == id).toList();
    } else if (state.currentSourceOnly) {
      final activeId = sl<ActiveSourceCubit>().state;
      final mode = forceMode ?? sl<ContentModeCubit>().state;
      if (modeSources().isNotEmpty &&
          (mode == ContentMode.shorts ||
              !modeSources().any((s) => s.id == activeId))) {
        // Either the active source is not one this mode searches (a video
        // catalogue while Shorts is open), or this IS Shorts, whose whole
        // catalogue space is its handful of drama sources and where a drama
        // usually sits on exactly one of them. Asking a single one of those
        // returns the wrong dramas or none, so the mode's own catalogues are
        // searched.
        sources = modeSources();
      } else {
        sources = [(id: activeId, name: _repo.displayName(activeId))];
        if (modeSources().length > 1) widenTo = modeSources();
      }
    } else {
      final prefs = sl<SearchSourcePrefs>();
      sources = modeSources().where((s) => prefs.isIncluded(s.id)).toList();
    }
    if (sources.isEmpty) {
      // Not a failure — there was nothing to search. Says so, rather than
      // reusing the generic "search failed" copy for a setup problem.
      emit(
        state.copyWith(
          status: SearchStatus.error,
          error: 'No sources are switched on for search.',
        ),
      );
      return;
    }

    // Wipe the search cache if the loaded-source set changed since last time, so
    // a newly added/removed source is reflected immediately (per-source keying
    // already keeps a new source out of the cache; this covers removes too).
    _repo.syncSearchCache();

    final acc = <SourceResultGroup>[];
    final failed = <String, SourceOutcome>{};
    var arrived = 0;
    final health = sl<SourceHealthStore>();

    Future<void> query(List<({String id, String name})> list) async {
      // What's genuinely in flight, so the screen's skeletons match reality
      // instead of its own guess at the source list.
      emit(
        state.copyWith(
          queriedSources: {...state.queriedSources, for (final s in list) s.id},
        ),
      );

      await Future.wait(
        list.map((s) async {
          final sw = Stopwatch()..start();
          try {
            final res = await _repo
                .searchStatus(
                  q,
                  sourceId: s.id,
                  filtersJson: state.filterSelectionFor(s.id),
                  cache: true,
                )
                .timeout(sourceTimeout, onTimeout: _timedOut);
            sw.stop();
            if (isClosed || gen != _runGen) return; // superseded/closed
            // Record health: a response over the slow threshold downgrades an
            // otherwise-ok outcome to "slow"; error/timeout/blocked mark it dead
            // (recoverably); empty-without-error stays ok (NOT a strike).
            var outcome = res.outcome;
            final responded =
                outcome == SourceOutcome.ok || outcome == SourceOutcome.empty;
            if (responded && sw.elapsed > SourceHealthStore.slowThreshold) {
              outcome = SourceOutcome.slow;
            }
            // ignore: unawaited_futures
            health.record(s.id, outcome, responseMs: sw.elapsedMilliseconds);
            if (!responded && outcome != SourceOutcome.slow) {
              failed[s.id] = outcome;
            }
            // Unreleased titles stay out of Search under the "everywhere"
            // rule only; the default keeps them findable here.
            final items = Unreleased.searching(res.items);
            if (items.isNotEmpty) {
              acc.add(
                SourceResultGroup(
                  sourceId: s.id,
                  sourceName: s.name,
                  items: items,
                  arrivalIndex: arrived++,
                ),
              );
              emit(
                state.copyWith(
                  status: SearchStatus.success,
                  groups: List.of(acc),
                  respondedSources: {...state.respondedSources, s.id},
                  failedSources: Map.of(failed),
                ),
              );
            } else {
              // No results, but the source DID answer — mark it responded
              // (without touching status/groups) so its pending skeleton clears
              // instead of sitting there forever. See
              // [SearchState.respondedSources].
              emit(
                state.copyWith(
                  respondedSources: {...state.respondedSources, s.id},
                  failedSources: Map.of(failed),
                ),
              );
            }
          } catch (_) {
            // searchStatus is no-throw, but stay defensive — never let one
            // source break the fan-out. Still mark it responded so its
            // skeleton clears.
            failed[s.id] = SourceOutcome.error;
            if (!isClosed && gen == _runGen) {
              emit(
                state.copyWith(
                  respondedSources: {...state.respondedSources, s.id},
                  failedSources: Map.of(failed),
                ),
              );
            }
          }
        }),
      );
    }

    // Health-aware ordering + skipping (best-effort; never breaks search). Only
    // for the wide passes: a source the person explicitly picked, or the single
    // active one, is always queried — skipping it would look like a silent
    // failure.
    // Sources the health check drops before they're ever queried. Reported as
    // failures rather than dropped silently: a fresh "dead" mark only comes
    // from a hard error, so "couldn't be reached" is what actually happened
    // last time — and the Retry on that row clears the mark, which is exactly
    // the recovery.
    List<({String id, String name})> healthy(
      List<({String id, String name})> asked,
    ) {
      final live = asked.where((s) => !health.isSkippable(s.id)).toList();
      // If EVERY source is currently skippable, the windows have likely all
      // lapsed-or-not together; rather than show nothing, retry them all.
      if (live.isEmpty) return asked;
      for (final s in asked) {
        if (!live.any((l) => l.id == s.id)) {
          failed[s.id] = SourceOutcome.error;
        }
      }
      int rank(SourceHealth h) => switch (h) {
        SourceHealth.ok => 0,
        SourceHealth.slow => 1,
        SourceHealth.dead => 2,
      };
      live.sort(
        (a, b) =>
            rank(health.statusOf(a.id)).compareTo(rank(health.statusOf(b.id))),
      );
      return live;
    }

    // A single explicitly-picked source is always asked; a wide pass drops
    // freshly-dead ones (healthy() records them as failures so the row still
    // says why).
    await query(sources.length == 1 ? sources : healthy(sources));

    // Nothing on the active source: ask the rest of the mode before concluding
    // the title does not exist. Skipped sources are already recorded as
    // failures, so they still read as "couldn't be reached" rather than
    // disappearing.
    if (acc.isEmpty && widenTo.isNotEmpty && !isClosed && gen == _runGen) {
      final asked = {for (final s in sources) s.id};
      final rest = widenTo.where((s) => !asked.contains(s.id)).toList();
      if (rest.isNotEmpty) await query(healthy(rest));
    }

    if (isClosed || gen != _runGen) return;
    // Finalize: if nothing came back, surface error-or-empty appropriately.
    if (acc.isEmpty) {
      emit(
        state.copyWith(
          status: failed.isNotEmpty ? SearchStatus.error : SearchStatus.success,
          groups: const [],
          failedSources: Map.of(failed),
        ),
      );
    } else {
      emit(
        state.copyWith(
          status: SearchStatus.success,
          groups: List.of(acc),
          failedSources: Map.of(failed),
        ),
      );
    }
  }

  /// Retries what failed, after clearing the health mark(s) first.
  ///
  /// That clear matters: a hard error marks a source dead, and [_runSearch]
  /// skips a freshly-dead source — so without it the retry the user just asked
  /// for would silently decline to run.
  ///
  /// With a [SearchRetryRequested.sourceId] this re-queries that one source and
  /// splices the result into the existing groups, so the sources that already
  /// answered keep their results instead of the whole view resetting. Without
  /// one it re-runs the search; the short-TTL cache means the sources that
  /// worked come back from memory while the failed ones (never cached) go live.
  Future<void> _onRetryRequested(
    SearchRetryRequested event,
    Emitter<SearchState> emit,
  ) async {
    final q = state.query.trim();
    if (q.isEmpty) return;
    final health = sl<SourceHealthStore>();
    final id = event.sourceId;

    if (id == null) {
      for (final failedId in state.failedSources.keys) {
        await health.clear(failedId);
      }
      await _runSearch(q, emit);
      return;
    }

    await health.clear(id);
    // Back to "still searching" for this one source: drops the failed row and
    // puts its skeleton back, so the retry is visibly doing something.
    emit(
      state.copyWith(
        respondedSources: {...state.respondedSources}..remove(id),
        failedSources: Map.of(state.failedSources)..remove(id),
      ),
    );

    final sw = Stopwatch()..start();
    final res = await _repo
        .searchStatus(
          q,
          sourceId: id,
          filtersJson: state.filterSelectionFor(id),
          cache: true,
        )
        .timeout(sourceTimeout, onTimeout: _timedOut);
    sw.stop();
    if (isClosed || state.query.trim() != q) return;

    var outcome = res.outcome;
    final responded =
        outcome == SourceOutcome.ok || outcome == SourceOutcome.empty;
    if (responded && sw.elapsed > SourceHealthStore.slowThreshold) {
      outcome = SourceOutcome.slow;
    }
    // ignore: unawaited_futures
    health.record(id, outcome, responseMs: sw.elapsedMilliseconds);

    final failed = Map.of(state.failedSources);
    if (responded || outcome == SourceOutcome.slow) {
      failed.remove(id);
    } else {
      failed[id] = outcome;
    }

    final groups = List<SourceResultGroup>.of(state.groups);
    if (res.items.isNotEmpty) {
      final idx = groups.indexWhere((g) => g.sourceId == id);
      final g = SourceResultGroup(
        sourceId: id,
        sourceName: _repo.displayName(id),
        items: res.items,
        arrivalIndex: idx >= 0 ? groups[idx].arrivalIndex : groups.length,
      );
      if (idx >= 0) {
        groups[idx] = g;
      } else {
        groups.add(g);
      }
    }

    emit(
      state.copyWith(
        // Mirrors _runSearch's finalize: still nothing to show and something
        // still broken means we're back on the error view.
        status: groups.isEmpty && failed.isNotEmpty
            ? SearchStatus.error
            : SearchStatus.success,
        groups: groups,
        respondedSources: {...state.respondedSources, id},
        queriedSources: {...state.queriedSources, id},
        failedSources: failed,
      ),
    );
  }

  /// Past searches that contain [query] (case-insensitive), newest-first.
  List<String> _historyMatches(String query) {
    final l = query.toLowerCase();
    return _history
        .recent()
        .where((e) {
          final el = e.toLowerCase();
          return el != l && el.contains(l);
        })
        .take(4)
        .toList();
  }

  /// History first (already de-duped against itself), then live titles that
  /// aren't already present. Capped so the list stays compact.
  List<String> _merge(List<String> history, List<String> live) {
    final out = <String>[...history];
    final seen = {for (final h in history) h.toLowerCase()};
    for (final t in live) {
      if (seen.add(t.toLowerCase())) out.add(t);
      if (out.length >= 8) break;
    }
    return out;
  }

  /// Stores the per-source filter selection (Aniyomi or Mihon, routed by the
  /// `mihon:` id prefix) and re-fetches that one source with the updated
  /// selection applied.
  ///
  /// An empty [SearchSourceFiltersApplied.selectionJson] clears the entry,
  /// reverting the source to unfiltered results on the next search.
  Future<void> _onSourceFiltersApplied(
    SearchSourceFiltersApplied event,
    Emitter<SearchState> emit,
  ) async {
    final isMihon = event.sourceId.startsWith('mihon:');
    final map = Map<String, String>.of(
      isMihon ? state.mihonFiltersBySource : state.aniFiltersBySource,
    );
    if (event.selectionJson.isEmpty) {
      map.remove(event.sourceId);
    } else {
      map[event.sourceId] = event.selectionJson;
    }
    emit(
      isMihon
          ? state.copyWith(mihonFiltersBySource: map)
          : state.copyWith(aniFiltersBySource: map),
    );
    final q = state.query.trim();
    if (q.isEmpty) {
      // Filters with an empty search box = browse. The idle screen's "Top
      // picks" comes from home(), which takes no filters, so without this the
      // selection was stored and then silently ignored — exactly what a source's
      // Sort/Genre/Year filters are for. Aniyomi treats no-query-plus-filters as
      // an ordinary search and extensions implement it that way, so we ask for
      // the same thing.
      await _browseWithFilters(event.sourceId, map[event.sourceId], emit);
      return;
    }
    final res = await _repo.searchStatus(
      q,
      sourceId: event.sourceId,
      filtersJson: map[event.sourceId],
    );
    if (isClosed || state.query.trim() != q) return;
    final groups = List<SourceResultGroup>.of(state.groups);
    final idx = groups.indexWhere((g) => g.sourceId == event.sourceId);
    if (res.items.isEmpty) {
      if (idx >= 0) groups.removeAt(idx);
    } else {
      final arrival = idx >= 0 ? groups[idx].arrivalIndex : groups.length;
      final g = SourceResultGroup(
        sourceId: event.sourceId,
        sourceName: _repo.displayName(event.sourceId),
        items: res.items,
        arrivalIndex: arrival,
      );
      if (idx >= 0) {
        groups[idx] = g;
      } else {
        groups.add(g);
      }
    }
    emit(state.copyWith(groups: groups));
  }

  /// Runs an empty-query search carrying only [filtersJson] and parks the
  /// results in `filteredBrowse`, which the idle screen shows in place of "Top
  /// picks". A cleared selection (null/empty) drops straight back to the normal
  /// idle view instead of issuing a pointless unfiltered search.
  ///
  /// Failures clear the browse rather than surfacing an error: this runs off a
  /// filter tap on the idle screen, and a source that rejects empty queries
  /// should leave the user on "Top picks", not on an error page.
  Future<void> _browseWithFilters(
    String sourceId,
    String? filtersJson,
    Emitter<SearchState> emit,
  ) async {
    if (filtersJson == null || filtersJson.isEmpty) {
      emit(
        state.copyWith(
          filteredBrowse: const [],
          filteredBrowseSourceId: '',
          filteredBrowseLoading: false,
        ),
      );
      return;
    }
    emit(state.copyWith(filteredBrowseLoading: true));
    try {
      final res = await _repo.searchStatus(
        '',
        sourceId: sourceId,
        filtersJson: filtersJson,
      );
      if (isClosed || state.query.trim().isNotEmpty) return;
      emit(
        state.copyWith(
          filteredBrowse: res.items,
          filteredBrowseSourceId: res.items.isEmpty ? '' : sourceId,
          filteredBrowsePage: 1,
          filteredBrowseLoadingMore: false,
          filteredBrowseLoading: false,
          filteredBrowseAtEnd: false,
        ),
      );
    } catch (_) {
      if (isClosed) return;
      emit(
        state.copyWith(
          filteredBrowse: const [],
          filteredBrowseSourceId: '',
          filteredBrowseLoading: false,
        ),
      );
    }
  }

  /// Appends the next page of a filters-only browse (infinite scroll).
  ///
  /// A source that returns nothing, or only titles already on screen, is out of
  /// pages — some sources repeat the first page forever rather than 404ing, so
  /// the dedupe result decides, not just an empty list.
  Future<void> _onFilteredBrowseMore(
    SearchFilteredBrowseMore event,
    Emitter<SearchState> emit,
  ) async {
    if (!state.canLoadMoreFilteredBrowse) return;
    final sourceId = state.filteredBrowseSourceId;
    final filtersJson = state.filterSelectionFor(sourceId);
    if (sourceId.isEmpty || filtersJson == null || filtersJson.isEmpty) return;

    final nextPage = state.filteredBrowsePage + 1;
    emit(state.copyWith(filteredBrowseLoadingMore: true));
    try {
      final res = await _repo.searchStatus(
        '',
        sourceId: sourceId,
        filtersJson: filtersJson,
        page: nextPage,
      );
      if (isClosed) return;
      final seen = {for (final i in state.filteredBrowse) i.url};
      final fresh = res.items.where((i) => !seen.contains(i.url)).toList();
      emit(
        state.copyWith(
          filteredBrowse: fresh.isEmpty
              ? state.filteredBrowse
              : [...state.filteredBrowse, ...fresh],
          filteredBrowsePage: nextPage,
          filteredBrowseLoadingMore: false,
          filteredBrowseAtEnd: fresh.isEmpty,
        ),
      );
    } catch (_) {
      if (isClosed) return;
      // Stop paging on failure rather than retrying on every scroll tick.
      emit(
        state.copyWith(
          filteredBrowseLoadingMore: false,
          filteredBrowseAtEnd: true,
        ),
      );
    }
  }

  /// Loads the metadata Search landing's discover grid for the requested
  /// filters. The whole grid (up to 100) is fetched once here; the UI pages it
  /// with a horizontal swipe, so there is no paging call to make per page.
  Future<void> _onDiscoverRequested(
    SearchDiscoverRequested event,
    Emitter<SearchState> emit,
  ) async {
    // The landing only ever shows the grid while the query box is empty; a
    // discover load that lands after the user started typing is stale.
    if (state.query.trim().isNotEmpty) return;
    // Remembered so a mode switch can refetch the same grid in the new mode's
    // catalogue — see [_onModeChanged].
    _lastDiscoverFilters = event.filters;
    emit(state.copyWith(discoverLoading: true));
    try {
      final items = await _repo.searchDiscoverFeed(event.filters);
      if (isClosed || state.query.trim().isNotEmpty) return;
      emit(state.copyWith(discoverItems: items, discoverLoading: false));
    } catch (_) {
      if (isClosed) return;
      emit(state.copyWith(discoverItems: const [], discoverLoading: false));
    }
  }

  /// Mode switched — drop everything the previous mode fetched. The query text
  /// is kept so re-running it in the new mode is one tap, but nothing is
  /// searched automatically: an all-sources fan-out is expensive and the user
  /// didn't ask for it by flipping mode.
  void _onModeChanged(SearchModeChanged event, Emitter<SearchState> emit) {
    _runGen++; // orphan any in-flight fan-out from the old mode
    emit(
      state.copyWith(
        status: SearchStatus.idle,
        groups: const [],
        respondedSources: const {},
        suggestions: const [],
        sourceFilter: kAllSources,
        ecosystem: SearchEcosystem.all,
        // The discover grid belongs to the mode it was fetched in (a manga
        // browse has no TMDB discover index). Drop it and refetch for the new
        // mode's catalogue — without the refetch the landing stayed blank until
        // the screen was reopened, since nothing else re-issued the request.
        discoverItems: const [],
        discoverLoading: false,
      ),
    );
    _reloadDiscoverIfIdle();
  }

  /// Re-issues the last discover fetch so the landing refills after its grid
  /// was dropped (a mode/provider switch). No-op when the grid was never
  /// fetched or the user has started typing — the landing only shows it idle.
  void _reloadDiscoverIfIdle() {
    final filters = _lastDiscoverFilters;
    if (filters == null || isClosed) return;
    // Queued rather than run inline: the emitter belongs to the handler that is
    // still unwinding, and re-entering it here would emit after it completes.
    add(SearchDiscoverRequested(filters));
  }

  void _onProviderChanged() {
    if (!isClosed) add(const SearchModeChanged());
  }

  @override
  Future<void> close() {
    _suggestDebounce?.cancel();
    _modeSub?.cancel();
    MetadataProviderPrefs.revision.removeListener(_onProviderChanged);
    return super.close();
  }
}
