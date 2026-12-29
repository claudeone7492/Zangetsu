import 'dart:async';

import 'package:flutter/foundation.dart';

import 'media_server_api.dart';
import 'media_server_models.dart';

/// One item and the server that holds it — the pair every screen needs once
/// more than one server is in play, since an item id means nothing without it.
@immutable
class ServerItem {
  const ServerItem({required this.server, required this.item});

  final MediaServer server;
  final MediaItem item;
}

/// What a merged call produced: the items, and the servers that didn't answer.
///
/// A server being down is not an error for the whole page — the other servers'
/// rows are still worth showing, and the page names the one that failed.
@immutable
class MultiServerPage {
  const MultiServerPage({required this.items, this.failed = const []});

  final List<ServerItem> items;
  final List<String> failed;

  bool get isEmpty => items.isEmpty;
}

/// The same browse calls, asked of every signed-in server at once.
///
/// VyseTV keeps a connection manager for this; here the servers are already a
/// list ([MediaServerStore]) and the clients are already per server
/// ([MediaServerStore.clientFor]), so what is left is the merge: ask all,
/// keep what answers, and mix the results instead of stacking one server's
/// whole page above another's.
class MultiServerLibrary {
  MultiServerLibrary({required this.servers, required this.apiFor});

  final List<MediaServer> servers;
  final MediaServerApi Function(MediaServer server) apiFor;

  /// What is half-watched anywhere, newest-stopped first as far as the servers
  /// report it, mixed across them and without the same title twice.
  Future<MultiServerPage> resume({int limit = 20}) =>
      _merged((api, server) => api.resume(server, limit: limit), limit: limit);

  /// Search every server at once. A term nobody has is an empty page, not a
  /// failure.
  Future<MultiServerPage> search(String term, {int limit = 30}) {
    final q = term.trim();
    if (q.isEmpty) return Future.value(const MultiServerPage(items: []));
    return _merged(
      (api, server) => api.search(server, q, limit: limit),
      limit: limit,
    );
  }

  Future<MultiServerPage> _merged(
    Future<List<MediaItem>> Function(MediaServerApi api, MediaServer server) call, {
    required int limit,
  }) async {
    if (servers.isEmpty) return const MultiServerPage(items: []);
    final per = await Future.wait([
      for (final s in servers)
        call(apiFor(s), s).then<List<ServerItem>?>(
          (items) => [for (final i in items) ServerItem(server: s, item: i)],
          onError: (Object _) => null,
        ),
    ]);
    final failed = [
      for (var i = 0; i < servers.length; i++)
        if (per[i] == null) servers[i].name,
    ];
    final lists = [for (final l in per) ?l];
    return MultiServerPage(
      items: _mix(lists, limit: limit),
      failed: failed,
    );
  }

  /// Round-robin across the servers, so the first row of each is seen before
  /// anyone's second, then de-duplicated by title.
  ///
  /// The same film on two servers is one row: an item id only means something
  /// on its own server, so the first server that reports it keeps it.
  static List<ServerItem> _mix(List<List<ServerItem>> lists, {required int limit}) {
    final out = <ServerItem>[];
    final seen = <String>{};
    final longest = lists.fold<int>(0, (m, l) => l.length > m ? l.length : m);
    for (var i = 0; i < longest; i++) {
      for (final list in lists) {
        if (i >= list.length) continue;
        final entry = list[i];
        if (!seen.add(_keyOf(entry.item))) continue;
        out.add(entry);
        if (out.length >= limit) return out;
      }
    }
    return out;
  }

  /// What makes two rows "the same title": an episode is its series and its
  /// place in it, a film is its name and year.
  static String _keyOf(MediaItem item) {
    if (item.type == 'Episode') {
      return 'ep|${(item.seriesName ?? item.name).toLowerCase()}'
          '|${item.seasonNumber ?? 0}|${item.episodeNumber ?? 0}';
    }
    return '${item.type}|${item.name.toLowerCase()}|${item.year ?? ''}';
  }
}
