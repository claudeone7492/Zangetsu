import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:watch_app/core/torrent/torrserver.dart';

/// A TorrServer that answers the four actions the app uses, and reports a
/// torrent's file list only after [listingCalls] status polls — which is what a
/// real one does while it fetches metadata.
class _Server implements HttpClientAdapter {
  _Server({this.listingCalls = 0, this.version = '1.2.0'});

  final int listingCalls;
  final String version;
  final List<Map<String, Object?>> actions = [];
  final List<String> urls = [];
  int _polls = 0;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    urls.add(options.uri.toString());
    if (options.uri.path == '/echo') {
      return _text(version);
    }
    final raw = options.data;
    final body = raw is Map
        ? Map<String, Object?>.from(raw)
        : jsonDecode('$raw') as Map<String, Object?>;
    actions.add(body);
    switch (body['action']) {
      case 'add':
        // A bare hash, the way the released build answers.
        return _text('aabbccddeeff00112233445566778899aabbccdd');
      case 'get':
        _polls++;
        if (_polls <= listingCalls) {
          return _text(
            jsonEncode({
              'hash': body['hash'],
              'title': 'Film',
              'stat': {'torrent_size': 1000, 'preloaded_bytes': 100},
              'file_stats': const [],
            }),
          );
        }
        return _text(
          jsonEncode({
            'hash': body['hash'],
            'title': 'Film',
            'stat': {
              'torrent_size': 1000,
              'preloaded_bytes': 400,
              'active_peers': 7,
              'download_speed': 250,
            },
            'file_stats': [
              {'id': 0, 'path': 'readme.nfo', 'length': 10},
              {'id': 1, 'path': 'Film.2024.1080p.mkv', 'length': 990},
            ],
          }),
        );
      default:
        return _text('');
    }
  }

  @override
  void close({bool force = false}) {}

  ResponseBody _text(String body) => ResponseBody.fromString(
    body,
    200,
    headers: {
      Headers.contentTypeHeader: [Headers.textPlainContentType],
    },
  );
}

TorrServerClient _client(_Server server) =>
    TorrServerClient(Dio()..httpClientAdapter = server, '192.168.1.5:8090');

void main() {
  test('an address is normalised the way people type it', () {
    expect(
      TorrServerClient.normalise('192.168.1.5:8090'),
      'http://192.168.1.5:8090',
    );
    expect(TorrServerClient.normalise('http://box:8090/'), 'http://box:8090');
    expect(TorrServerClient.normalise('  https://x/torr  '), 'https://x/torr');
    expect(TorrServerClient.normalise(''), '');
  });

  test('a server that answers says its version', () async {
    final server = _Server(version: '1.2.0');
    expect(await _client(server).version(), '1.2.0');
    expect(server.urls.single, 'http://192.168.1.5:8090/echo');
  });

  test('a torrent is added, then read back with its files', () async {
    final server = _Server();
    final client = _client(server);

    final hash = await client.add('magnet:?xt=urn:btih:abc');
    final torrent = await client.get(hash);

    expect(hash, 'aabbccddeeff00112233445566778899aabbccdd');
    expect(torrent!.title, 'Film');
    expect(torrent.progress, closeTo(0.4, 0.001));
    expect(torrent.peers, 7);
    expect(torrent.speedBps, 250);
    // The largest video file, not the .nfo that sits beside it.
    expect(torrent.playableFileId, 1);
    expect(server.actions.first['action'], 'add');
    expect(server.actions.first['link'], 'magnet:?xt=urn:btih:abc');
    expect(server.actions[1], {'action': 'get', 'hash': hash});
  });

  test('a stream waits for the file list and answers with its URL', () async {
    final server = _Server(listingCalls: 1);
    final phases = <double>[];

    final url = await _client(server).stream(
      'magnet:?xt=urn:btih:abc',
      onProgress: (progress, peers) => phases.add(progress),
      poll: Duration.zero,
    );

    expect(
      url,
      'http://192.168.1.5:8090/stream/'
      'aabbccddeeff00112233445566778899aabbccdd/1',
    );
    // Told about each poll, the last one the file list arrived on.
    expect(phases, [0.1, 0.4]);
  });

  test('a torrent the server never lists does not hang the player', () async {
    final server = _Server(listingCalls: 1000);
    await expectLater(
      _client(server).stream(
        'magnet:?xt=urn:btih:abc',
        poll: Duration.zero,
        timeout: const Duration(milliseconds: 40),
      ),
      throwsA(isA<TorrServerException>()),
    );
  });

  test('removing a torrent says so on the wire', () async {
    final server = _Server();
    await _client(server).remove('aabbccddeeff00112233445566778899aabbccdd');
    expect(server.actions.single, {
      'action': 'rem',
      'hash': 'aabbccddeeff00112233445566778899aabbccdd',
    });
  });
}
