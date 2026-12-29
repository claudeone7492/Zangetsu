import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/media_server/library_events.dart';
import '../../core/media_server/media_server_api.dart';
import '../../core/media_server/media_server_models.dart';
import '../../core/media_server/media_server_store.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../l10n/l10n.dart';
import 'media_server_detail_screen.dart';
import 'media_server_play.dart';

/// One library: its films or its series, as a grid of posters.
class MediaServerLibraryScreen extends StatefulWidget {
  const MediaServerLibraryScreen({
    super.key,
    required this.server,
    required this.library,
    this.client,
  });

  final MediaServer server;
  final MediaLibrary library;

  /// Injected by tests; the app builds one from the stored token.
  final MediaServerApi? client;

  static Route<void> route({
    required MediaServer server,
    required MediaLibrary library,
  }) => MaterialPageRoute(
    builder: (_) => MediaServerLibraryScreen(server: server, library: library),
  );

  @override
  State<MediaServerLibraryScreen> createState() =>
      _MediaServerLibraryScreenState();
}

class _MediaServerLibraryScreenState extends State<MediaServerLibraryScreen> {
  late final _client =
      widget.client ?? MediaServerStore.clientFor(widget.server);
  late Future<List<MediaItem>> _items = _load();

  /// The server's push channel: a scan that lands while this library is open
  /// re-reads it, which is the moment a newly added title should appear.
  StreamSubscription<LibraryChange>? _changes;

  @override
  void initState() {
    super.initState();
    _changes = LibraryEvents.of(widget.server).listen((change) {
      if (!mounted) return;
      // A change to another library still re-reads this one: the ids in the
      // event are the server's, and a cheap re-read beats tracking them.
      setState(() {
        _items = _load();
      });
    });
  }

  @override
  void dispose() {
    _changes?.cancel();
    super.dispose();
  }

  Future<List<MediaItem>> _load() {
    final kinds = widget.library.kind == LibraryKind.shows
        ? const {'Series'}
        : const {'Movie'};
    return _client.children(widget.server, widget.library.id, types: kinds);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(title: Text(widget.library.name)),
      body: FutureBuilder<List<MediaItem>>(
        future: _items,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '${snapshot.error}',
                      style: AppText.body.copyWith(color: AppColors.danger),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 12),
                    TextButton(
                      onPressed: () => setState(() => _items = _load()),
                      child: Text(l10n.retry),
                    ),
                  ],
                ),
              ),
            );
          }
          final items = snapshot.data;
          if (items == null) {
            return const Center(child: CircularProgressIndicator());
          }
          if (items.isEmpty) {
            return Center(
              child: Text(l10n.mediaServerEmpty, style: AppText.caption),
            );
          }
          return GridView.builder(
            padding: const EdgeInsets.all(16),
            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: 150,
              childAspectRatio: 0.56,
              crossAxisSpacing: 10,
              mainAxisSpacing: 14,
            ),
            itemCount: items.length,
            itemBuilder: (context, i) {
              final item = items[i];
              return GestureDetector(
                onTap: () => Navigator.push(
                  context,
                  MediaServerDetailScreen.route(
                    server: widget.server,
                    item: item,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    MediaServerPoster(
                      server: widget.server,
                      item: item,
                      width: 150,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      item.name,
                      style: AppText.caption,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }
}
