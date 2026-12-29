// The merge rules, which are the whole of the multi-server library: every
// server is asked, a server that fails is named rather than fatal, rows are
// mixed instead of stacked, and the same title on two servers is one row.

import 'package:flutter_test/flutter_test.dart';
import 'package:watch_app/core/media_server/media_server_api.dart';
import 'package:watch_app/core/media_server/media_server_models.dart';
import 'package:watch_app/core/media_server/multi_server.dart';

MediaServer server(String id, String name) => MediaServer(
  id: id,
  kind: MediaServerKind.jellyfin,
  name: name,
  url: 'http://$id.test:8096',
  userId: 'u',
  userName: 'bob',
  token: 'tok',
);

MediaItem movie(String name, {int? year}) =>
    MediaItem(id: 'm-$name', name: name, type: 'Movie', year: year);

MediaItem episode(String series, int season, int ep) => MediaItem(
  id: 'e-$series-$season-$ep',
  name: 'Episode $ep',
  type: 'Episode',
  seriesName: series,
  seasonNumber: season,
  episodeNumber: ep,
);

/// A server that answers what the test says, or throws.
class FakeApi implements MediaServerApi {
  FakeApi({
    this.resumeItems = const [],
    this.searchItems = const [],
    this.broken = false,
  });

  List<MediaItem> resumeItems;
  List<MediaItem> searchItems;
  bool broken;
  final asked = <String>[];

  void _check(String what) {
    asked.add(what);
    if (broken) throw StateError('down');
  }

  @override
  Future<List<MediaItem>> resume(MediaServer s, {int limit = 20}) async {
    _check('resume:${s.id}');
    return resumeItems;
  }

  @override
  Future<List<MediaItem>> search(
    MediaServer s,
    String term, {
    Set<String> types = const {},
    int limit = 30,
  }) async {
    _check('search:${s.id}:$term');
    return searchItems;
  }

  @override
  dynamic noSuchMethod(Invocation i) =>
      throw UnimplementedError('${i.memberName}');
}

void main() {
  final home = server('home', 'Home');
  final attic = server('attic', 'Attic');

  test('rows are mixed across servers, not stacked', () async {
    final lib = MultiServerLibrary(
      servers: [home, attic],
      apiFor: (s) => FakeApi(
        resumeItems: s.id == 'home'
            ? [movie('A'), movie('B')]
            : [movie('C'), movie('D')],
      ),
    );
    final page = await lib.resume();
    expect(page.items.map((e) => e.item.name), ['A', 'C', 'B', 'D']);
    expect(page.items.map((e) => e.server.id), [
      'home',
      'attic',
      'home',
      'attic',
    ]);
    expect(page.failed, isEmpty);
  });

  test('a server that fails is named, and the others still answer', () async {
    final lib = MultiServerLibrary(
      servers: [home, attic],
      apiFor: (s) =>
          FakeApi(broken: s.id == 'attic', resumeItems: [movie('A')]),
    );
    final page = await lib.resume();
    expect(page.items.map((e) => e.item.name), ['A']);
    expect(page.failed, ['Attic']);
  });

  test('every server failing is an empty page that names them all', () async {
    final lib = MultiServerLibrary(
      servers: [home, attic],
      apiFor: (_) => FakeApi(broken: true),
    );
    final page = await lib.resume();
    expect(page.isEmpty, isTrue);
    expect(page.failed, ['Home', 'Attic']);
  });

  test(
    'the same film on two servers is one row, from the first server',
    () async {
      final lib = MultiServerLibrary(
        servers: [home, attic],
        apiFor: (_) => FakeApi(resumeItems: [movie('Dune', year: 2021)]),
      );
      final page = await lib.resume();
      expect(page.items, hasLength(1));
      expect(page.items.single.server.id, 'home');
    },
  );

  test(
    'the same episode of the same show is one row, whatever its id',
    () async {
      final lib = MultiServerLibrary(
        servers: [home, attic],
        apiFor: (s) => FakeApi(
          resumeItems: [
            episode('Severance', 1, 3),
            if (s.id == 'attic') episode('severance', 1, 3),
          ],
        ),
      );
      final page = await lib.resume();
      expect(page.items, hasLength(1));
    },
  );

  test('different episodes of one show are different rows', () async {
    final lib = MultiServerLibrary(
      servers: [home],
      apiFor: (_) => FakeApi(
        resumeItems: [episode('Severance', 1, 3), episode('Severance', 1, 4)],
      ),
    );
    expect((await lib.resume()).items, hasLength(2));
  });

  test('the limit is a cap on the merged page', () async {
    final lib = MultiServerLibrary(
      servers: [home, attic],
      apiFor: (s) => FakeApi(
        resumeItems: [
          for (final n in ['A', 'B', 'C']) movie('${s.id}-$n'),
        ],
      ),
    );
    expect((await lib.resume(limit: 4)).items, hasLength(4));
  });

  test('search asks every server and merges the answers', () async {
    final lib = MultiServerLibrary(
      servers: [home, attic],
      apiFor: (s) => FakeApi(searchItems: [movie(s.id)]),
    );
    final page = await lib.search('dune');
    expect(page.items.map((e) => e.item.name), ['home', 'attic']);
  });

  test('an empty search asks nothing at all', () async {
    final api = FakeApi(searchItems: [movie('A')]);
    final lib = MultiServerLibrary(servers: [home], apiFor: (_) => api);
    expect((await lib.search('   ')).items, isEmpty);
    expect(api.asked, isEmpty);
  });

  test('no servers is an empty page, not an error', () async {
    final lib = MultiServerLibrary(servers: const [], apiFor: (_) => FakeApi());
    final page = await lib.resume();
    expect(page.isEmpty, isTrue);
    expect(page.failed, isEmpty);
  });
}
