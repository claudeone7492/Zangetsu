import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:watch_app/core/debrid/debrid_result.dart';
import 'package:watch_app/core/debrid/all_debrid_client.dart';
import 'package:watch_app/core/debrid/premiumize_client.dart';
import 'package:watch_app/core/debrid/real_debrid_client.dart';
import 'package:watch_app/core/debrid/torbox_client.dart';

class _SeqAdapter implements HttpClientAdapter {
  _SeqAdapter(this.handlers);
  final List<ResponseBody Function(RequestOptions)> handlers;
  int i = 0;
  final seen = <RequestOptions>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    seen.add(options);
    if (i >= handlers.length) {
      return ResponseBody.fromString(
        'unexpected ${options.method} ${options.uri}',
        500,
      );
    }
    return handlers[i++](options);
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody _json(Object body, [int status = 200]) => ResponseBody.fromString(
      jsonEncode(body),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );

void main() {
  const magnet =
      'magnet:?xt=urn:btih:0123456789abcdef0123456789abcdef01234567';
  const token = 'test-token';

  group('RealDebridClient', () {
    test('validateToken is true on 200 /user', () async {
      final adapter = _SeqAdapter([(_) => _json({'id': 1, 'username': 'x'})]);
      final dio = Dio(BaseOptions(baseUrl: RealDebridClient.kBase))
        ..httpClientAdapter = adapter;
      expect(await RealDebridClient(dio: dio).validateToken(token), isTrue);
    });

    test('validateToken is false on 401', () async {
      final adapter = _SeqAdapter([(_) => _json({'error': 'bad'}, 401)]);
      final dio = Dio(BaseOptions(baseUrl: RealDebridClient.kBase))
        ..httpClientAdapter = adapter;
      expect(await RealDebridClient(dio: dio).validateToken(token), isFalse);
    });

    test('resolve happy path: addMagnet → select → unrestrict', () async {
      final adapter = _SeqAdapter([
        (o) {
          expect(o.path, '/torrents/addMagnet');
          return _json({'id': 'tid'});
        },
        (o) {
          expect(o.path, '/torrents/info/tid');
          return _json({
            'status': 'waiting_files_selection',
            'files': [
              {'id': 1, 'path': '/sample.mkv', 'bytes': 10},
              {'id': 2, 'path': '/episode.mkv', 'bytes': 999},
            ],
          });
        },
        (o) {
          expect(o.path, '/torrents/selectFiles/tid');
          return _json({});
        },
        (o) {
          expect(o.path, '/torrents/info/tid');
          return _json({
            'status': 'downloaded',
            'links': ['https://hoster.example/f'],
          });
        },
        (o) {
          expect(o.path, '/unrestrict/link');
          return _json({
            'download': 'https://cdn.example/episode.mkv',
            'filename': 'episode.mkv',
            'filesize': 999,
          });
        },
      ]);
      final dio = Dio(BaseOptions(baseUrl: RealDebridClient.kBase))
        ..httpClientAdapter = adapter;
      final out = await RealDebridClient(dio: dio).resolve(
        magnet,
        token: token,
        timeout: const Duration(seconds: 10),
      );
      expect(out.url, 'https://cdn.example/episode.mkv');
      expect(out.filename, 'episode.mkv');
    });

    test('Prefer (requireCached) fails when RD starts downloading', () async {
      final adapter = _SeqAdapter([
        (_) => _json({'id': 'tid'}),
        (_) => _json({
              'status': 'waiting_files_selection',
              'files': [
                {'id': 1, 'path': '/ep.mkv', 'bytes': 10},
              ],
            }),
        (_) => _json({}), // selectFiles
        (_) => _json({'status': 'downloading'}),
        (_) => _json({}), // delete
      ]);
      final dio = Dio(BaseOptions(baseUrl: RealDebridClient.kBase))
        ..httpClientAdapter = adapter;
      try {
        await RealDebridClient(dio: dio).resolve(
          magnet,
          token: token,
          timeout: const Duration(seconds: 10),
          requireCached: true,
        );
        fail('expected notCached');
      } on DebridException catch (e) {
        expect(e.kind, DebridFailure.notCached);
      }
    });
  });

  group('TorBoxClient', () {
    test('validateToken is true on success', () async {
      final adapter = _SeqAdapter([
        (_) => _json({
              'success': true,
              'data': {'id': 1, 'email': 'a@b.c'},
            }),
      ]);
      final dio = Dio(BaseOptions(baseUrl: TorBoxClient.kBase))
        ..httpClientAdapter = adapter;
      expect(await TorBoxClient(dio: dio).validateToken(token), isTrue);
    });

    test('Prefer skips create when checkcached misses', () async {
      final adapter = _SeqAdapter([
        (o) {
          expect(o.path, '/torrents/checkcached');
          return _json({'success': true, 'data': {}});
        },
      ]);
      final dio = Dio(BaseOptions(baseUrl: TorBoxClient.kBase))
        ..httpClientAdapter = adapter;
      try {
        await TorBoxClient(dio: dio).resolve(
          magnet,
          token: token,
          timeout: const Duration(seconds: 10),
          requireCached: true,
        );
        fail('expected notCached');
      } on DebridException catch (e) {
        expect(e.kind, DebridFailure.notCached);
      }
    });

    test('resolve happy path: cached → create → permalink', () async {
      final adapter = _SeqAdapter([
        (_) => _json({
              'success': true,
              'data': {
                '0123456789abcdef0123456789abcdef01234567': {'name': 'ep'},
              },
            }),
        (o) {
          expect(o.path, '/torrents/createtorrent');
          return _json({
            'success': true,
            'data': {'torrent_id': 42},
          });
        },
        (o) {
          expect(o.path, '/torrents/mylist');
          return _json({
            'success': true,
            'data': {
              'id': 42,
              'download_finished': true,
              'files': [
                {'id': 7, 'name': 'episode.mkv', 'size': 1234},
              ],
            },
          });
        },
      ]);
      final dio = Dio(BaseOptions(baseUrl: TorBoxClient.kBase))
        ..httpClientAdapter = adapter;
      final out = await TorBoxClient(dio: dio).resolve(
        magnet,
        token: token,
        timeout: const Duration(seconds: 10),
        requireCached: true,
      );
      expect(out.url, contains('torrent_id=42'));
      expect(out.url, contains('file_id=7'));
      expect(out.url, contains('redirect=true'));
      expect(out.filename, 'episode.mkv');
    });
  });

  group('AllDebridClient', () {
    test('validateToken reads the v4 envelope', () async {
      final ok = _SeqAdapter([
        (_) => _json({
          'status': 'success',
          'data': {
            'user': {'username': 'x'},
          },
        }),
      ]);
      final dio = Dio(BaseOptions(baseUrl: AllDebridClient.kBase))
        ..httpClientAdapter = ok;
      expect(await AllDebridClient(dio: dio).validateToken(token), isTrue);

      final refused = _SeqAdapter([
        (_) => _json({
          'status': 'error',
          'error': {'code': 'AUTH_BAD_APIKEY', 'message': 'bad key'},
        }),
      ]);
      final dio2 = Dio(BaseOptions(baseUrl: AllDebridClient.kBase))
        ..httpClientAdapter = refused;
      expect(await AllDebridClient(dio: dio2).validateToken(token), isFalse);
    });

    test('resolve: upload → poll ready → files → unlock', () async {
      final adapter = _SeqAdapter([
        (o) {
          expect(o.path, '/v4/magnet/upload');
          expect(o.data, containsPair('magnets[]', magnet));
          return _json({
            'status': 'success',
            'data': {
              'magnets': [
                {'id': 99, 'uri': magnet},
              ],
            },
          });
        },
        (o) {
          expect(o.path, '/v4.1/magnet/status');
          return _json({
            'status': 'success',
            'data': {
              'magnets': [
                {'id': 99, 'statusCode': 4, 'status': 'Ready'},
              ],
            },
          });
        },
        (o) {
          expect(o.path, '/v4/magnet/files');
          return _json({
            'status': 'success',
            'data': {
              'magnets': [
                {
                  'id': 99,
                  'files': [
                    {
                      'n': 'Release',
                      'e': [
                        {'n': 'sample.mkv', 's': 10, 'l': 'https://ad/sample'},
                        {'n': 'episode.mkv', 's': 999, 'l': 'https://ad/ep'},
                      ],
                    },
                  ],
                },
              ],
            },
          });
        },
        (o) {
          expect(o.path, '/v4/link/unlock');
          expect(o.data, containsPair('link', 'https://ad/ep'));
          return _json({
            'status': 'success',
            'data': {
              'link': 'https://cdn.example/episode.mkv',
              'filename': 'episode.mkv',
            },
          });
        },
      ]);
      final dio = Dio(BaseOptions(baseUrl: AllDebridClient.kBase))
        ..httpClientAdapter = adapter;
      final out = await AllDebridClient(
        dio: dio,
      ).resolve(magnet, token: token, timeout: const Duration(seconds: 10));
      expect(out.url, 'https://cdn.example/episode.mkv');
      expect(out.filename, 'episode.mkv');
      expect(out.bytes, 999);
    });

    test(
      'Prefer fails fast when instant says the hash is not cached',
      () async {
        final adapter = _SeqAdapter([
          (o) {
            expect(o.path, '/v4/magnet/instant');
            expect(
              o.queryParameters['magnets[]'],
              contains('0123456789abcdef'),
            );
            return _json({
              'status': 'success',
              'data': {
                'magnets': [
                  {
                    'magnet': '0123456789abcdef0123456789abcdef01234567',
                    'instant': false,
                  },
                ],
              },
            });
          },
        ]);
        final dio = Dio(BaseOptions(baseUrl: AllDebridClient.kBase))
          ..httpClientAdapter = adapter;
        try {
          await AllDebridClient(dio: dio).resolve(
            magnet,
            token: token,
            timeout: const Duration(seconds: 10),
            requireCached: true,
          );
          fail('expected notCached');
        } on DebridException catch (e) {
          expect(e.kind, DebridFailure.notCached);
        }
      },
    );

    test('a magnet-level error code surfaces as a failure', () async {
      final adapter = _SeqAdapter([
        (_) => _json({
          'status': 'success',
          'data': {
            'magnets': [
              {
                'error': {'code': 'MAGNET_INVALID_URI', 'message': 'nope'},
              },
            ],
          },
        }),
      ]);
      final dio = Dio(BaseOptions(baseUrl: AllDebridClient.kBase))
        ..httpClientAdapter = adapter;
      try {
        await AllDebridClient(
          dio: dio,
        ).resolve(magnet, token: token, timeout: const Duration(seconds: 10));
        fail('expected a failure');
      } on DebridException catch (e) {
        expect(e.kind, DebridFailure.error);
        expect(e.message, contains('MAGNET_INVALID_URI'));
      }
    });
  });

  group('PremiumizeClient', () {
    test('validateToken reads status success', () async {
      final ok = _SeqAdapter([
        (_) => _json({'status': 'success', 'customer_id': '1'}),
      ]);
      final dio = Dio(BaseOptions(baseUrl: PremiumizeClient.kBase))
        ..httpClientAdapter = ok;
      expect(await PremiumizeClient(dio: dio).validateToken(token), isTrue);

      final bad = _SeqAdapter([
        (_) => _json({'status': 'error', 'message': 'auth'}, 401),
      ]);
      final dio2 = Dio(BaseOptions(baseUrl: PremiumizeClient.kBase))
        ..httpClientAdapter = bad;
      expect(await PremiumizeClient(dio: dio2).validateToken(token), isFalse);
    });

    test('a cached magnet resolves straight from directdl', () async {
      final adapter = _SeqAdapter([
        (o) {
          expect(o.path, '/transfer/directdl');
          expect(o.data, containsPair('src', magnet));
          return _json({
            'status': 'success',
            'content': [
              {'path': '/sample.mkv', 'size': 10, 'link': 'https://pm/sample'},
              {
                'path': '/episode.mkv',
                'size': 999,
                'stream_link': 'https://pm/stream',
              },
            ],
          });
        },
      ]);
      final dio = Dio(BaseOptions(baseUrl: PremiumizeClient.kBase))
        ..httpClientAdapter = adapter;
      final out = await PremiumizeClient(
        dio: dio,
      ).resolve(magnet, token: token, timeout: const Duration(seconds: 10));
      expect(out.url, 'https://pm/stream');
      expect(out.filename, 'episode.mkv');
      expect(out.bytes, 999);
    });

    test('an uncached magnet walks transfer → folder list', () async {
      final adapter = _SeqAdapter([
        (_) => _json({'status': 'error', 'message': 'not cached'}),
        (o) {
          expect(o.path, '/transfer/create');
          return _json({'status': 'success', 'id': 'tr1'});
        },
        (o) {
          expect(o.path, '/transfer/list');
          return _json({
            'status': 'success',
            'transfers': [
              {'id': 'tr1', 'status': 'finished', 'folder_id': 'f1'},
            ],
          });
        },
        (o) {
          expect(o.path, '/folder/list');
          expect(o.data, containsPair('id', 'f1'));
          return _json({
            'status': 'success',
            'content': [
              {'type': 'folder', 'id': 'f2', 'name': 'Season 1'},
              {'type': 'file', 'name': 'notes.txt', 'size': 1, 'link': ''},
            ],
          });
        },
        (_) => _json({
          'status': 'success',
          'content': [
            {
              'type': 'file',
              'name': 'episode.mkv',
              'size': 999,
              'link': 'https://pm/ep',
            },
          ],
        }),
      ]);
      final dio = Dio(BaseOptions(baseUrl: PremiumizeClient.kBase))
        ..httpClientAdapter = adapter;
      final out = await PremiumizeClient(
        dio: dio,
      ).resolve(magnet, token: token, timeout: const Duration(seconds: 30));
      expect(out.url, 'https://pm/ep');
      expect(out.filename, 'episode.mkv');
    });

    test('Prefer fails fast when cache/check says no', () async {
      final adapter = _SeqAdapter([
        (o) {
          expect(o.path, '/cache/check');
          return _json({
            'status': 'success',
            'response': [false],
          });
        },
      ]);
      final dio = Dio(BaseOptions(baseUrl: PremiumizeClient.kBase))
        ..httpClientAdapter = adapter;
      try {
        await PremiumizeClient(dio: dio).resolve(
          magnet,
          token: token,
          timeout: const Duration(seconds: 10),
          requireCached: true,
        );
        fail('expected notCached');
      } on DebridException catch (e) {
        expect(e.kind, DebridFailure.notCached);
      }
    });
  });
}
