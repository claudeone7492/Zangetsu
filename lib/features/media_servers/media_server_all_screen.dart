import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/media_server/media_server_models.dart';
import '../../core/media_server/media_server_store.dart';
import '../../core/media_server/multi_server.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../l10n/l10n.dart';
import 'media_server_detail_screen.dart';
import 'media_server_play.dart';

/// Every signed-in server at once: what is half-watched anywhere, and one
/// search box that asks them all.
///
/// The merge is [MultiServerLibrary]'s; this screen only lays the answer out.
/// A server that doesn't answer is named at the top and the rest still show,
/// because one unreachable box in the house is not a reason to hide the other.
class MediaServerAllScreen extends StatefulWidget {
  const MediaServerAllScreen({super.key, this.servers, this.library});

  /// Defaults to the stored servers; tests pass their own.
  final List<MediaServer>? servers;

  /// Defaults to one over [servers] with the stored clients; tests pass their
  /// own.
  final MultiServerLibrary? library;

  static Route<void> route({List<MediaServer>? servers}) => MaterialPageRoute(
    builder: (_) => MediaServerAllScreen(servers: servers),
  );

  @override
  State<MediaServerAllScreen> createState() => _MediaServerAllScreenState();
}

class _MediaServerAllScreenState extends State<MediaServerAllScreen> {
  late final List<MediaServer> _servers =
      widget.servers ?? MediaServerStore.servers.value;
  late final MultiServerLibrary _library =
      widget.library ??
      MultiServerLibrary(
        servers: _servers,
        apiFor: MediaServerStore.clientFor,
      );

  final _search = TextEditingController();
  Timer? _debounce;

  Future<MultiServerPage>? _resume;
  Future<MultiServerPage>? _results;
  String _term = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  void _load() {
    _resume = _library.resume();
  }

  Future<void> _refresh() async {
    setState(_load);
    if (_term.isNotEmpty) {
      setState(() {
        _results = _library.search(_term);
      });
    }
    await Future.wait([?_resume, ?_results]);
  }

  void _typed(String value) {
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
    _debounce = Timer(const Duration(milliseconds: 300), () {
      if (!mounted) return;
      setState(() {
        _results = _library.search(term);
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(
        title: const Text('All servers'),
        actions: [
          IconButton(
            tooltip: l10n.refresh,
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _refresh,
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: ListView(
          padding: const EdgeInsets.only(bottom: 32),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
              child: TextField(
                controller: _search,
                onChanged: _typed,
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.search_rounded),
                  hintText: 'Search every server',
                  suffixIcon: _term.isEmpty
                      ? null
                      : IconButton(
                          tooltip: l10n.clear,
                          icon: const Icon(Icons.close_rounded),
                          onPressed: () {
                            _debounce?.cancel();
                            _search.clear();
                            setState(() {
                              _term = '';
                              _results = null;
                            });
                          },
                        ),
                ),
              ),
            ),
            if (_term.isNotEmpty)
              _Page(
                future: _results,
                emptyText: l10n.noResultsFor(_term),
                onRetry: _refresh,
              )
            else
              _Page(
                future: _resume,
                title: l10n.mediaServerContinue,
                emptyText: l10n.mediaServerEmpty,
                onRetry: _refresh,
              ),
          ],
        ),
      ),
    );
  }
}

class _Page extends StatelessWidget {
  const _Page({
    required this.future,
    required this.emptyText,
    required this.onRetry,
    this.title,
  });

  final Future<MultiServerPage>? future;
  final String emptyText;
  final Future<void> Function() onRetry;
  final String? title;

  @override
  Widget build(BuildContext context) {
    final pending = future;
    if (pending == null) return const _LoadingLine();
    return FutureBuilder<MultiServerPage>(
      future: pending,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const _LoadingLine();
        }
        final page = snapshot.data;
        if (page == null) return _ErrorLine(onRetry: onRetry);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (page.failed.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                child: Text(
                  page.failed.length == 1
                      ? '${page.failed.single} didn’t answer.'
                      : '${page.failed.join(', ')} didn’t answer.',
                  style: AppText.caption.copyWith(color: AppColors.danger),
                ),
              ),
            if (page.isEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                child: Text(emptyText, style: AppText.caption),
              )
            else if (title != null)
              _Row(title: title!, page: page)
            else
              for (final entry in page.items) _Tile(entry: entry),
          ],
        );
      },
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.title, required this.page});

  final String title;
  final MultiServerPage page;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
          child: Text(title, style: AppText.headline),
        ),
        SizedBox(
          height: 262,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: page.items.length,
            separatorBuilder: (_, _) => const SizedBox(width: 10),
            itemBuilder: (context, i) {
              final entry = page.items[i];
              return SizedBox(
                width: 110,
                child: InkWell(
                  onTap: () => Navigator.push(
                    context,
                    MediaServerDetailScreen.route(
                      server: entry.server,
                      item: entry.item,
                    ),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      MediaServerPoster(
                        server: entry.server,
                        item: entry.item,
                        width: 110,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        entry.item.name,
                        style: AppText.caption,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      // Which box holds this row: two servers can carry the
                      // same show, and only this says where it came from.
                      Text(
                        entry.server.name,
                        style: AppText.caption.copyWith(
                          color: AppColors.textTertiary,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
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

class _Tile extends StatelessWidget {
  const _Tile({required this.entry});

  final ServerItem entry;

  @override
  Widget build(BuildContext context) {
    final item = entry.item;
    final subtitle = [
      ?item.year?.toString(),
      ?item.episodeCode,
      entry.server.name,
    ].join(' · ');
    return ListTile(
      onTap: () => Navigator.push(
        context,
        MediaServerDetailScreen.route(server: entry.server, item: item),
      ),
      leading: MediaServerPoster(server: entry.server, item: item, width: 44),
      title: Text(
        item.name,
        style: AppText.body,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: Text(subtitle, style: AppText.caption),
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
  const _ErrorLine({required this.onRetry});

  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
      child: Row(
        children: [
          Expanded(
            child: Text(
              'A server didn’t answer.',
              style: AppText.caption,
            ),
          ),
          TextButton(onPressed: onRetry, child: Text(l10n.retry)),
        ],
      ),
    );
  }
}
