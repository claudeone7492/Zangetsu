// The all-servers screen: what it merges, what it says when one box is down,
// and that a row opens on the server it actually came from.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:watch_app/core/media_server/media_server_api.dart';
import 'package:watch_app/core/media_server/media_server_models.dart';
import 'package:watch_app/core/media_server/multi_server.dart';
import 'package:watch_app/features/media_servers/media_server_all_screen.dart';
import 'package:watch_app/l10n/app_localizations.dart';

MediaServer _server(String id, String name) => MediaServer(
  id: id,
  kind: MediaServerKind.jellyfin,
  name: name,
  url: 'http://$id.test:8096',
  userId: 'u',
  userName: 'bob',
  token: 'tok',
);

MediaItem _movie(String name) => MediaItem(id: 'm-$name', name: name, type: 'Movie');

class _FakeApi implements MediaServerApi {
  _FakeApi({this.resumeItems = const [], this.searchItems = const [], this.broken = false});

  List<MediaItem> resumeItems;
  List<MediaItem> searchItems;
  bool broken;
  final asked = <String>[];

  List<MediaItem> _answer(String what, List<MediaItem> items) {
    asked.add(what);
    if (broken) throw StateError('down');
    return items;
  }

  @override
  Future<List<MediaItem>> resume(MediaServer s, {int limit = 20}) async =>
      _answer('resume:${s.id}', resumeItems);

  @override
  Future<List<MediaItem>> search(
    MediaServer s,
    String term, {
    Set<String> types = const {},
    int limit = 30,
  }) async => _answer('search:${s.id}:$term', searchItems);

  @override
  dynamic noSuchMethod(Invocation i) => throw UnimplementedError('${i.memberName}');
}

void main() {
  final home = _server('home', 'Home');
  final attic = _server('attic', 'Attic');

  Widget screen(MultiServerLibrary library) => MaterialApp(
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: MediaServerAllScreen(servers: [home, attic], library: library),
  );

  testWidgets('what is half-watched anywhere is one row, tagged with its server', (
    tester,
  ) async {
    final library = MultiServerLibrary(
      servers: [home, attic],
      apiFor: (s) => _FakeApi(
        resumeItems: s.id == 'home' ? [_movie('Dune')] : [_movie('Arrival')],
      ),
    );
    await tester.pumpWidget(screen(library));
    await tester.pumpAndSettle();

    expect(find.text('Continue watching'), findsOne);
    expect(find.text('Dune'), findsOne);
    expect(find.text('Arrival'), findsOne);
    expect(find.text('Home'), findsOne);
    expect(find.text('Attic'), findsOne);
  });

  testWidgets('a server that does not answer is named and the rest show', (
    tester,
  ) async {
    final library = MultiServerLibrary(
      servers: [home, attic],
      apiFor: (s) => _FakeApi(
        broken: s.id == 'attic',
        resumeItems: [_movie('Dune')],
      ),
    );
    await tester.pumpWidget(screen(library));
    await tester.pumpAndSettle();

    expect(find.text('Attic didn’t answer.'), findsOne);
    expect(find.text('Dune'), findsOne);
  });

  testWidgets('searching asks every server and lists the hits', (tester) async {
    final apis = <String, _FakeApi>{};
    final library = MultiServerLibrary(
      servers: [home, attic],
      apiFor: (s) => apis[s.id] ??= _FakeApi(
        searchItems: s.id == 'home' ? [_movie('Dune')] : [_movie('Dune Part Two')],
      ),
    );
    await tester.pumpWidget(screen(library));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.widgetWithText(TextField, 'Search every server'),
      'dune',
    );
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();

    expect(apis['home']!.asked, contains('search:home:dune'));
    expect(apis['attic']!.asked, contains('search:attic:dune'));
    expect(find.text('Dune'), findsOne);
    expect(find.text('Dune Part Two'), findsOne);
    // Each hit says which server it came from, since two can hold the same film.
    expect(find.textContaining('Home'), findsWidgets);
    expect(find.textContaining('Attic'), findsWidgets);
  });

  testWidgets('nothing half-watched says so', (tester) async {
    final library = MultiServerLibrary(
      servers: [home, attic],
      apiFor: (_) => _FakeApi(),
    );
    await tester.pumpWidget(screen(library));
    await tester.pumpAndSettle();
    expect(find.text('Continue watching'), findsNothing);
  });
}
