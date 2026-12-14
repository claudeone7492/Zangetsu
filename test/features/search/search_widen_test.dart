import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:watch_app/core/aniyomi/aniyomi_filters.dart';
import 'package:watch_app/core/di/injector.dart' show sl;
import 'package:watch_app/core/mode/content_mode.dart';
import 'package:watch_app/core/mode/content_mode_cubit.dart';
import 'package:watch_app/core/models/episode.dart';
import 'package:watch_app/core/models/home_section.dart';
import 'package:watch_app/core/models/media_detail.dart';
import 'package:watch_app/core/models/media_item.dart';
import 'package:watch_app/core/models/provider_info.dart';
import 'package:watch_app/core/models/video_source.dart';
import 'package:watch_app/core/playback/search_history.dart';
import 'package:watch_app/core/playback/search_prefs.dart';
import 'package:watch_app/core/playback/search_source_prefs.dart';
import 'package:watch_app/core/playback/source_health_store.dart';
import 'package:watch_app/core/provider/provider_registry.dart';
import 'package:watch_app/core/repository/source_repository.dart';
import 'package:watch_app/core/search/title_suggestion_service.dart';
import 'package:watch_app/core/state/active_source_cubit.dart';
import 'package:watch_app/features/search/bloc/search_bloc.dart';
import 'package:watch_app/features/search/bloc/search_event.dart';

// ---------------------------------------------------------------------------
// Single-source search is the default, so a title only another catalogue
// carries — every short drama, for one — came back as "nothing found" while
// the source holding it was never asked. These pin the widening: the active
// source is asked first, and when it answers nothing the rest of the mode's
// sources are asked too. A source that DOES answer keeps the run to itself.
// ---------------------------------------------------------------------------

// ---------------------------------------------------------------------------
// Fakes — same shapes as test/features/search/search_bloc_ani_filters_test.dart
// ---------------------------------------------------------------------------

/// Fake prefs: overrides all Hive-accessing getters so no box needs to be
/// open. `currentSourceOnly => false` (unlike the ani-filters template) so the
/// bloc actually takes the all-sources fan-out branch under test.
class _FakeSearchPrefs extends SearchPrefs {
  @override
  String? get contentFilterName => null;
  @override
  String? get audioFilterName => null;
  @override
  String? get statusFilterName => null;
  @override
  String? get sortName => null;
  @override
  String? get genre => null;
  @override
  int? get decade => null;
  @override
  bool get currentSourceOnly => true;

  @override
  Future<void> setContentFilterName(String name) async {}
  @override
  Future<void> setAudioFilterName(String name) async {}
  @override
  Future<void> setStatusFilterName(String name) async {}
  @override
  Future<void> setSortName(String name) async {}
  @override
  Future<void> setGenre(String? genre) async {}
  @override
  Future<void> setDecade(int? decade) async {}
  @override
  Future<void> setCurrentSourceOnly(bool value) async {}
}

/// Same prefs with the all-sources fan-out on.
class _FakeAllSourcesPrefs extends _FakeSearchPrefs {
  @override
  bool get currentSourceOnly => false;
}

/// Registry stub so unprefixed ids (`anikoto`, `reelshort`) type as video
/// without a booted provider runtime. Everything else is unused here.
class _FakeProviderRegistry implements ProviderRegistry {
  @override
  dynamic noSuchMethod(Invocation invocation) => null;

  @override
  String? typeOf(String id) => null;

  @override
  Map<String, String> typeMapOf() => const {};
}

/// Fake history: no Hive box needed.
class _FakeSearchHistory extends SearchHistory {
  @override
  List<String> recent() => [];
  @override
  Future<void> add(String query) async {}
  @override
  Future<void> remove(String query) async {}
  @override
  Future<void> clear() async {}
}

/// Fake title-suggestion service: returns empty instantly (no network).
class _FakeSuggestions extends TitleSuggestionService {
  _FakeSuggestions() : super(Dio());

  @override
  Future<List<String>> suggest(String query, {int limit = 8}) async => [];
}

/// Every source participates in search — the exclusion pref isn't what this
/// test is about.
class _FakeSearchSourcePrefs extends SearchSourcePrefs {
  @override
  bool isIncluded(String id) => true;
}

/// Every source reads as healthy and is never skipped — health-based
/// ordering/skipping isn't what this test is about.
class _FakeSourceHealthStore extends SourceHealthStore {
  @override
  SourceHealth statusOf(String id) => SourceHealth.ok;
  @override
  bool isSkippable(String id) => false;
  @override
  Future<void> record(
    String id,
    SourceOutcome outcome, {
    int? responseMs,
  }) async {}
}

/// Fake repository: `implements` (NOT `extends`) so the SourceRepository
/// constructor — which requires ProviderManager/CloudStreamManager/etc. — is
/// never called. Records every sourceId `searchStatus` is actually called
/// with: that's the direct evidence of whether `_modeSources()` narrowed the
/// fan-out before it reached the network layer, since a source dropped by
/// mode-filtering never gets this far at all.
class _FakeRepo implements SourceRepository {
  @override
  List<({String id, String name})> get pickableSources => loadedSources;

  /// What `loadedSources` reports as installed — set per test to a mixed
  /// anime+manga list.
  List<({String id, String name})> loadedSourcesSeed = const [];

  /// Items handed back for a given sourceId; missing entries return empty
  /// (no results, no error).
  final Map<String, List<MediaItem>> itemsFor = {};

  /// Every sourceId `searchStatus` was actually called with.
  final List<String> searchedSourceIds = [];
  final List<String?> homeSourceIds = [];

  @override
  Future<({List<MediaItem> items, SourceOutcome outcome})> searchStatus(
    String query, {
    String category = 'sub',
    String? sourceId,
    String? filtersJson,
    bool cache = false,
    int page = 1,
  }) async {
    if (sourceId != null) searchedSourceIds.add(sourceId);
    final items = itemsFor[sourceId] ?? const <MediaItem>[];
    return (
      items: items,
      outcome: items.isEmpty ? SourceOutcome.empty : SourceOutcome.ok,
    );
  }

  @override
  String displayName(String sourceId) => sourceId;

  @override
  List<({String id, String name})> get loadedSources => loadedSourcesSeed;

  @override
  String get sourceId => 'ani:1';

  @override
  void syncSearchCache() {}

  // ── Everything else — never called in these tests ─────────────────────────
  // Any SourceRepository member not overridden here is never exercised by
  // these tests; route it to a clear failure so the fake doesn't have to
  // track every member the interface grows.
  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();

  @override
  bool hasSource(String sourceId) => throw UnimplementedError();

  @override
  Future<List<MediaItem>> popular({
    String category = 'sub',
    int dateRange = 7,
    int page = 1,
    String? sourceId,
  }) => throw UnimplementedError();

  @override
  Future<List<HomeSection>> home({
    String category = 'sub',
    String? sourceId,
  }) async {
    homeSourceIds.add(sourceId);
    return const [];
  }

  @override
  Future<List<MediaItem>> search(
    String query, {
    String category = 'sub',
    String? sourceId,
  }) => throw UnimplementedError();

  @override
  Future<List<MediaItem>> browseMore(BrowseMore more, int page) =>
      throw UnimplementedError();

  @override
  Future<List<AniyomiFilter>> aniFilters(String sourceId) =>
      throw UnimplementedError();

  @override
  Future<MediaDetail> detail(
    String url, {
    String category = 'sub',
    String? sourceId,
    void Function(MediaDetail partial)? onPartial,
    bool Function()? abandoned,
  }) => throw UnimplementedError();

  @override
  Future<List<Episode>> episodes(
    String url, {
    String category = 'sub',
    String? sourceId,
  }) => throw UnimplementedError();

  @override
  Future<List<VideoSource>> sources(
    String episodeUrl, {
    String? sourceId,
    bool fast = false,
  }) => throw UnimplementedError();

  @override
  void invalidateSources(
    String episodeUrl, {
    String? sourceId,
    bool includePrefetch = false,
  }) => throw UnimplementedError();

  @override
  void prefetch(String episodeUrl, {String? sourceId}) =>
      throw UnimplementedError();
}

// ---------------------------------------------------------------------------
// Helpers
// ---------------------------------------------------------------------------

MediaItem _fakeItem(String sourceId) => MediaItem(
  id: 'id-$sourceId',
  title: 'Naruto',
  url: 'https://example.com/$sourceId',
  type: ProviderType.anime,
  sourceId: sourceId,
);

// ---------------------------------------------------------------------------
// Tests
// ---------------------------------------------------------------------------

void main() {
  late Directory tempDir;
  late ActiveSourceCubit activeSource;
  late ContentModeCubit modeCubit;
  late _FakeRepo repo;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('search_widen_test');
    Hive.init(tempDir.path);

    activeSource = ActiveSourceCubit();
    modeCubit = await ContentModeCubit.create(activeSource);
    sl.registerSingleton<ContentModeCubit>(modeCubit);
    sl.registerSingleton<ActiveSourceCubit>(activeSource);
    sl.registerSingleton<SearchSourcePrefs>(_FakeSearchSourcePrefs());
    sl.registerSingleton<SourceHealthStore>(_FakeSourceHealthStore());
    sl.registerSingleton<ProviderRegistry>(_FakeProviderRegistry());

    repo = _FakeRepo();
  });

  tearDown(() async {
    await modeCubit.close();
    await activeSource.close();
    await sl.reset();
    await Hive.close();
    try {
      await tempDir.delete(recursive: true);
    } catch (_) {}
  });

  SearchBloc build() {
    final bloc = SearchBloc(
      repo: repo,
      history: _FakeSearchHistory(),
      prefs: _FakeSearchPrefs(),
      suggestions: _FakeSuggestions(),
    );
    addTearDown(bloc.close);
    return bloc;
  }

  Future<void> run(SearchBloc bloc, String query) async {
    bloc.add(SearchRunRequested(query));
    await Future<void>.delayed(const Duration(milliseconds: 40));
  }

  test('a drama the active source does not carry still comes back', () async {
    await modeCubit.setMode(ContentMode.anime);
    activeSource.setSource('anikoto');
    repo.loadedSourcesSeed = const [
      (id: 'anikoto', name: 'Anikoto'),
      (id: 'reelshort', name: 'ReelShort'),
    ];
    // The anime scraper knows nothing about short dramas.
    repo.itemsFor['reelshort'] = [_fakeItem('reelshort')];

    final bloc = build();
    await run(bloc, 'Returned After 100 Years, My Pets Rule the World');

    expect(repo.searchedSourceIds, ['anikoto', 'reelshort']);
    expect(bloc.state.groups.single.sourceId, 'reelshort');
  });

  test('an answer from the active source keeps the run to itself', () async {
    await modeCubit.setMode(ContentMode.anime);
    activeSource.setSource('anikoto');
    repo.loadedSourcesSeed = const [
      (id: 'anikoto', name: 'Anikoto'),
      (id: 'reelshort', name: 'ReelShort'),
    ];
    repo.itemsFor['anikoto'] = [_fakeItem('anikoto')];

    final bloc = build();
    await run(bloc, 'naruto');

    expect(repo.searchedSourceIds, ['anikoto']);
  });

  test('all-sources mode asks everything, as it always did', () async {
    await modeCubit.setMode(ContentMode.anime);
    activeSource.setSource('anikoto');
    repo.loadedSourcesSeed = const [
      (id: 'anikoto', name: 'Anikoto'),
      (id: 'reelshort', name: 'ReelShort'),
    ];
    repo.itemsFor['reelshort'] = [_fakeItem('reelshort')];

    final bloc = SearchBloc(
      repo: repo,
      history: _FakeSearchHistory(),
      prefs: _FakeAllSourcesPrefs(),
      suggestions: _FakeSuggestions(),
    );
    addTearDown(bloc.close);
    await run(bloc, 'pets rule');

    expect(repo.searchedSourceIds.toSet(), {'anikoto', 'reelshort'});
  });

  test('Shorts asks its drama catalogues, not the active video source',
      () async {
    await modeCubit.setMode(ContentMode.shorts);
    activeSource.setSource('anikoto');
    repo.loadedSourcesSeed = const [
      (id: 'anikoto', name: 'Anikoto'),
      (id: 'reelshort', name: 'ReelShort'),
    ];
    repo.itemsFor['reelshort'] = [_fakeItem('reelshort')];

    final bloc = build();
    await run(bloc, 'my pets rule the world');

    expect(repo.searchedSourceIds, ['reelshort']);
    expect(bloc.state.groups.single.sourceId, 'reelshort');
  });

  test('Shorts searches every drama catalogue, not just the active one',
      () async {
    await modeCubit.setMode(ContentMode.shorts);
    repo.loadedSourcesSeed = const [
      (id: 'reelshort', name: 'ReelShort'),
      (id: 'goodshort', name: 'GoodShort'),
    ];
    activeSource.setSource('reelshort');
    // The active drama catalogue does not carry this one; GoodShort does.
    repo.itemsFor['goodshort'] = [_fakeItem('goodshort')];

    final bloc = build();
    await run(bloc, 'my pets rule the world');

    expect(repo.searchedSourceIds.toSet(), {'reelshort', 'goodshort'});
    expect(bloc.state.groups.single.sourceId, 'goodshort');
  });
}
