import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/media_server/library_events.dart';
import '../../core/media_server/media_server_api.dart';
import '../../core/media_server/media_server_models.dart';
import '../../core/media_server/server_brand.dart';
import '../../core/media_server/media_server_store.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../l10n/l10n.dart';
import 'media_server_detail_screen.dart';
import 'media_server_library_screen.dart';
import 'media_server_live_screen.dart';
import 'media_server_play.dart';

/// One server, opened: what was being watched, what is next, and its libraries.
///
/// The rows are the server's own: `Resume` and `NextUp` are what Jellyfin's
/// home screen shows, so the app agrees with every other client in the house.
/// The field at the top searches the server itself, which is the only way to
/// find a title that is not on the first page of a library, or that this account
/// may see but another may not.
class MediaServerHomeScreen extends StatefulWidget {
  const MediaServerHomeScreen({super.key, required this.server, this.client});

  final MediaServer server;

  /// Injected by tests; the app builds one from the stored token.
  final MediaServerApi? client;

  static Route<void> route(MediaServer server) =>
      MaterialPageRoute(builder: (_) => MediaServerHomeScreen(server: server));

  @override
  State<MediaServerHomeScreen> createState() => _MediaServerHomeScreenState();
}

class _MediaServerHomeScreenState extends State<MediaServerHomeScreen> {
  late final _client =
      widget.client ?? MediaServerStore.clientFor(widget.server);

  Future<List<MediaLibrary>>? _libraries;
  Future<List<MediaItem>>? _resume;
  Future<List<MediaItem>>? _nextUp;

  final _search = TextEditingController();
  Timer? _debounce;

  /// What the field holds once it stops changing; empty means the rows.
  String _term = '';
  Future<List<MediaItem>>? _results;

  static const _debounceFor = Duration(milliseconds: 300);

  /// The server's own push channel: a scan that lands while this screen is
  /// open re-reads the rows instead of leaving them stale until a pull.
  StreamSubscription<LibraryChange>? _changes;

  @override
  void initState() {
    super.initState();
    _load();
    _changes = LibraryEvents.of(widget.server).listen((change) {
      if (!mounted) return;
      // A change to one library still means this page is out of date, and a
      // change elsewhere on the server is rare enough not to matter.
      unawaited(_refresh());
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _changes?.cancel();
    _search.dispose();
    super.dispose();
  }

  void _load() {
    _libraries = _client.libraries(widget.server);
    _resume = _client.resume(widget.server);
    _nextUp = _client.nextUp(widget.server);
  }

  Future<void> _refresh() async {
    setState(_load);
    if (_term.isNotEmpty) {
      setState(() {
        _results = _client.search(widget.server, _term);
      });
    }
    await Future.wait([_libraries!, _resume!, _nextUp!, ?_results]);
  }

  /// Typing asks the server, but only once the typing stops: every keystroke
  /// would otherwise be a request against a home server that has to index it.
  void _onSearchChanged(String value) {
    _debounce?.cancel();
    final term = value.trim();
    if (term.isEmpty) {
      setState(() {
        _term = '';
        _results = null;
      });
      return;
    }
    setState(() => _term = term);
    _debounce = Timer(_debounceFor, () {
      if (!mounted) return;
      setState(() {
        _results = _client.search(widget.server, term);
      });
    });
  }

  void _clearSearch() {
    _debounce?.cancel();
    _search.clear();
    setState(() {
      _term = '';
      _results = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            ServerBrandMark(widget.server.kind, size: 22),
            const SizedBox(width: 10),
            Flexible(child: Text(widget.server.name)),
          ],
        ),
        actions: [
          IconButton(
            tooltip: context.l10n.mediaServerLiveTv,
            icon: const Icon(Icons.live_tv_rounded),
            onPressed: () => Navigator.of(
              context,
            ).push(MediaServerLiveScreen.route(widget.server, client: _client)),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: ListView(
          padding: const EdgeInsets.only(bottom: 32),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 8, 4),
              child: TextField(
                controller: _search,
                onChanged: _onSearchChanged,
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.search_rounded),
                  hintText: l10n.search,
                  suffixIcon: _term.isEmpty
                      ? null
                      : IconButton(
                          tooltip: l10n.clear,
                          icon: const Icon(Icons.close_rounded),
                          onPressed: _clearSearch,
                        ),
                ),
              ),
            ),
            if (_term.isNotEmpty)
              _Results(
                term: _term,
                future: _results,
                server: widget.server,
                onRetry: _refresh,
              )
            else ...[
              _Row(
                title: l10n.mediaServerContinue,
                future: _resume!,
                server: widget.server,
                onRetry: _refresh,
              ),
              _Row(
                title: l10n.mediaServerNextUp,
                future: _nextUp!,
                server: widget.server,
                onRetry: _refresh,
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
                child: Text(l10n.mediaServerLibraries, style: AppText.headline),
              ),
              FutureBuilder<List<MediaLibrary>>(
                future: _libraries,
                builder: (context, snapshot) {
                  if (snapshot.hasError) {
                    return _ErrorLine(
                      message: '${snapshot.error}',
                      onRetry: _refresh,
                    );
                  }
                  final libraries = snapshot.data;
                  if (libraries == null) {
                    return const _LoadingLine();
                  }
                  if (libraries.isEmpty) {
                    return Padding(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 0),
                      child: Text(
                        l10n.mediaServerEmpty,
                        style: AppText.caption,
                      ),
                    );
                  }
                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final library in libraries)
                          ActionChip(
                            avatar: Icon(
                              library.wantsPosters
                                  ? Icons.movie_outlined
                                  : Icons.queue_music_rounded,
                              size: 18,
                            ),
                            label: Text(library.name),
                            onPressed: () => Navigator.push(
                              context,
                              MediaServerLibraryScreen.route(
                                server: widget.server,
                                library: library,
                              ),
                            ),
                          ),
                      ],
                    ),
                  );
                },
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({
    required this.title,
    required this.future,
    required this.server,
    required this.onRetry,
  });

  final String title;
  final Future<List<MediaItem>> future;
  final MediaServer server;
  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<MediaItem>>(
      future: future,
      builder: (context, snapshot) {
        final items = snapshot.data ?? const <MediaItem>[];
        // Nothing to say yet, or nothing to say at all: the row stays out of
        // the way rather than showing an empty heading.
        if (items.isEmpty && !snapshot.hasError) {
          return snapshot.connectionState == ConnectionState.waiting
              ? const _LoadingLine()
              : const SizedBox.shrink();
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
              child: Text(title, style: AppText.headline),
            ),
            if (snapshot.hasError)
              _ErrorLine(message: '${snapshot.error}', onRetry: onRetry)
            else
              SizedBox(
                height: 236,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: items.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 10),
                  itemBuilder: (context, i) =>
                      _Card(server: server, item: items[i]),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _Results extends StatelessWidget {
  const _Results({
    required this.term,
    required this.future,
    required this.server,
    required this.onRetry,
  });

  final String term;
  final Future<List<MediaItem>>? future;
  final MediaServer server;
  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final pending = future;
    if (pending == null) return const _LoadingLine();
    return FutureBuilder<List<MediaItem>>(
      future: pending,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _ErrorLine(
            message: l10n.searchFailedTryAgain,
            onRetry: onRetry,
          );
        }
        final items = snapshot.data;
        if (items == null) return const _LoadingLine();
        if (items.isEmpty) {
          return Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
            child: Text(l10n.noResultsFor(term), style: AppText.caption),
          );
        }
        return Column(
          children: [
            for (final item in items) _ResultTile(server: server, item: item),
          ],
        );
      },
    );
  }
}

/// One search hit: a poster small enough to keep the title first, and the year
/// and episode code that tell two same-named titles apart.
class _ResultTile extends StatelessWidget {
  const _ResultTile({required this.server, required this.item});

  final MediaServer server;
  final MediaItem item;

  @override
  Widget build(BuildContext context) {
    final subtitle = [?item.year?.toString(), ?item.episodeCode].join(' · ');
    return ListTile(
      onTap: () => Navigator.push(
        context,
        MediaServerDetailScreen.route(server: server, item: item),
      ),
      leading: MediaServerPoster(server: server, item: item, width: 44),
      title: Text(
        item.name,
        style: AppText.body,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: subtitle.isEmpty
          ? null
          : Text(subtitle, style: AppText.caption),
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.server, required this.item});

  final MediaServer server;
  final MediaItem item;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => Navigator.push(
        context,
        MediaServerDetailScreen.route(server: server, item: item),
      ),
      child: SizedBox(
        width: 110,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            MediaServerPoster(server: server, item: item, width: 110),
            const SizedBox(height: 6),
            Text(
              item.name,
              style: AppText.caption,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            if (item.episodeCode case final code?)
              Text(code, style: AppText.caption),
          ],
        ),
      ),
    );
  }
}

class _LoadingLine extends StatelessWidget {
  const _LoadingLine();

  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.fromLTRB(20, 16, 20, 0),
    child: LinearProgressIndicator(minHeight: 2),
  );
}

class _ErrorLine extends StatelessWidget {
  const _ErrorLine({required this.message, required this.onRetry});

  final String message;
  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              message,
              style: AppText.caption.copyWith(color: AppColors.danger),
            ),
          ),
          TextButton(
            onPressed: () => onRetry(),
            child: Text(context.l10n.retry),
          ),
        ],
      ),
    );
  }
}
