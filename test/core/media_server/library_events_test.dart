// The library-change socket against a real local websocket: what a scan's
// burst turns into, what is ignored, and that stopping actually stops.

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:watch_app/core/media_server/library_events.dart';
import 'package:watch_app/core/media_server/media_server_models.dart';

MediaServer _server({String url = 'http://media.test:8096'}) => MediaServer(
  id: 'srv1',
  kind: MediaServerKind.jellyfin,
  name: 'Home',
  url: url,
  userId: 'u1',
  userName: 'bob',
  token: 'tok-123',
);

/// A server that upgrades every request and lets the test push frames.
class FakeSocket {
  late HttpServer server;
  final connections = <WebSocket>[];
  final paths = <Uri>[];

  String get base => 'http://127.0.0.1:${server.port}';

  Future<void> start() async {
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((req) async {
      paths.add(req.uri);
      final ws = await WebSocketTransformer.upgrade(req);
      connections.add(ws);
    });
  }

  void send(Object? frame) {
    for (final ws in connections) {
      ws.add(frame is String ? frame : jsonEncode(frame));
    }
  }

  Future<void> dropAll() async {
    for (final ws in connections) {
      await ws.close();
    }
    connections.clear();
  }

  Future<void> stop() => server.close(force: true);
}

String libraryChanged({
  List<String> folders = const [],
  List<String> added = const [],
  List<String> removed = const [],
  List<String> updated = const [],
}) => jsonEncode({
  'MessageType': 'LibraryChanged',
  'MessageId': 'm1',
  'Data': {
    'Folders': folders,
    'ItemsAdded': added,
    'ItemsRemoved': removed,
    'ItemsUpdated': updated,
  },
});

void main() {
  late FakeSocket fake;

  setUp(() async {
    fake = FakeSocket();
    await fake.start();
  });

  tearDown(() => fake.stop());

  LibraryEventSocket socket({
    Duration quiet = const Duration(milliseconds: 120),
    Duration retryBase = const Duration(milliseconds: 50),
  }) => LibraryEventSocket(
    server: MediaServer(
      id: 'srv1',
      kind: MediaServerKind.jellyfin,
      name: 'Home',
      url: fake.base,
      userId: 'u1',
      userName: 'bob',
      token: 'tok-123',
    ),
    deviceId: 'dev-1',
    quiet: quiet,
    retryBase: retryBase,
  );

  Future<void> connected(LibraryEventSocket s) async {
    s.start();
    for (var i = 0; i < 100 && fake.connections.isEmpty; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
  }

  test('the socket address swaps the scheme and carries the token', () {
    final http = LibraryEventSocket(server: _server(), deviceId: 'dev-1');
    expect(http.uri.scheme, 'ws');
    expect(http.uri.path, '/socket');
    expect(http.uri.queryParameters['api_key'], 'tok-123');
    expect(http.uri.queryParameters['deviceId'], 'dev-1');

    final https = LibraryEventSocket(
      server: _server(url: 'https://media.test:8920'),
      deviceId: 'dev-1',
    );
    expect(https.uri.scheme, 'wss');
    expect(https.uri.port, 8920);
  });

  test('a scan emits one event once the burst goes quiet', () async {
    final s = socket();
    final got = <LibraryChange>[];
    s.changes.listen(got.add);
    await connected(s);

    fake.send(libraryChanged(folders: ['lib1'], added: ['a1']));
    fake.send(libraryChanged(folders: ['lib1'], added: ['a2']));
    fake.send(libraryChanged(folders: ['lib2'], updated: ['u1']));
    await Future<void>.delayed(const Duration(milliseconds: 300));

    expect(got, hasLength(1));
    expect(got.single.serverId, 'srv1');
    expect(got.single.libraryIds, {'lib1', 'lib2'});
    expect(got.single.itemsAdded, isTrue);
    expect(got.single.itemsUpdated, isTrue);
    expect(got.single.itemsRemoved, isFalse);
    s.dispose();
  });

  test('a removal carries the ids of what went away', () async {
    final s = socket();
    final got = <LibraryChange>[];
    s.changes.listen(got.add);
    await connected(s);

    fake.send(libraryChanged(folders: ['lib1'], removed: ['gone-1', 'gone-2']));
    await Future<void>.delayed(const Duration(milliseconds: 300));

    expect(got.single.removedItemIds, {'gone-1', 'gone-2'});
    expect(got.single.itemsRemoved, isTrue);
    s.dispose();
  });

  test(
    'a change with no folders is the whole server, and stays that way',
    () async {
      final s = socket();
      final got = <LibraryChange>[];
      s.changes.listen(got.add);
      await connected(s);

      fake.send(libraryChanged(folders: ['lib1'], added: ['a1']));
      fake.send(libraryChanged(added: ['a2']));
      await Future<void>.delayed(const Duration(milliseconds: 300));

      expect(got.single.targetsWholeServer, isTrue);
      expect(got.single.libraryIds, isEmpty);
      s.dispose();
    },
  );

  test('keep-alives and other message types are ignored', () async {
    final s = socket();
    final got = <LibraryChange>[];
    s.changes.listen(got.add);
    await connected(s);

    fake.send({'MessageType': 'ForceKeepAlive', 'Data': 60});
    fake.send({'MessageType': 'UserDataChanged', 'Data': {}});
    fake.send('not json');
    fake.send({'MessageType': 'LibraryChanged', 'Data': {}});
    await Future<void>.delayed(const Duration(milliseconds: 300));

    expect(got, isEmpty);
    s.dispose();
  });

  test('stop closes the socket and silences it', () async {
    final s = socket();
    final got = <LibraryChange>[];
    s.changes.listen(got.add);
    await connected(s);
    expect(s.isConnected, isTrue);

    s.stop();
    await Future<void>.delayed(const Duration(milliseconds: 150));
    expect(s.isConnected, isFalse);

    // A frame arriving after the stop must not surface.
    fake.send(libraryChanged(added: ['a1']));
    await Future<void>.delayed(const Duration(milliseconds: 300));
    expect(got, isEmpty);
    s.dispose();
  });

  test('a dropped socket reconnects and keeps reporting', () async {
    final s = socket();
    final got = <LibraryChange>[];
    s.changes.listen(got.add);
    await connected(s);
    expect(fake.connections, hasLength(1));

    await fake.dropAll();
    for (var i = 0; i < 100 && fake.connections.isEmpty; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
    expect(fake.connections, isNotEmpty, reason: 'the socket reconnected');

    fake.send(libraryChanged(added: ['a9']));
    await Future<void>.delayed(const Duration(milliseconds: 300));
    expect(got.single.itemsAdded, isTrue);
    s.dispose();
  });
}
