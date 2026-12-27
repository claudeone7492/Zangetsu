import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:watch_app/core/media_server/media_server_api.dart';
import 'package:watch_app/core/media_server/media_server_models.dart';
import 'package:watch_app/core/media_server/plex_client.dart';

void main() {
  const server = MediaServer(
    id: 'http://10.0.0.5:32400',
    kind: MediaServerKind.plex,
    name: 'Attic',
    url: 'http://10.0.0.5:32400/',
    userId: '',
    userName: '',
    token: 'tok-123',
  );

  PlexClient client(Future<http.Response> Function(http.Request) handler) =>
      PlexClient(
        deviceId: 'dev-1',
        serverUrl: server.url,
        token: server.token,
        httpClient: MockClient(handler),
      );

  http.Response json(Object body, [int code = 200]) => http.Response(
    jsonEncode(body),
    code,
    headers: {'content-type': 'application/json'},
  );

  test(
    'a DVR names its channels, which become rows with a tune path',
    () async {
      final asked = <String>[];
      final c = client((req) async {
        asked.add(req.url.path);
        if (req.url.path == '/livetv/dvrs') {
          return json({
            'MediaContainer': {
              'Dvr': [
                {'key': '1', 'uuid': 'abc'},
              ],
            },
          });
        }
        return json({
          'MediaContainer': {
            'Channel': [
              {
                'key': '/livetv/dvrs/1/channels/4f2a',
                'title': 'BBC One',
                'channelNumber': '101',
                'thumb': '/livetv/dvrs/1/channels/4f2a/thumb',
              },
              {
                'key': '/livetv/dvrs/1/channels/9c11',
                'title': 'A channel with no number',
              },
              // A row without a key cannot be tuned, so it is not offered.
              {'title': 'Broken'},
            ],
          },
        });
      });

      final channels = await c.liveChannels(server);

      expect(asked, ['/livetv/dvrs', '/livetv/dvrs/1/channels']);
      expect(channels.map((c) => c.name), [
        '101 · BBC One',
        'A channel with no number',
      ]);
      expect(channels.first.id, '/livetv/dvrs/1/channels/4f2a');
      expect(channels.first.imageTag, '/livetv/dvrs/1/channels/4f2a/thumb');
    },
  );

  test(
    'a server with no tuner answers no channels rather than an error',
    () async {
      final c = client(
        (req) async => json({'MediaContainer': <String, Object?>{}}),
      );

      expect(await c.liveChannels(server), isEmpty);
      expect(await c.livePrograms(server), isEmpty);
    },
  );

  test('what is on now comes from each channel own guide', () async {
    final asked = <String>[];
    final c = client((req) async {
      asked.add(req.url.path);
      if (req.url.path == '/livetv/dvrs') {
        return json({
          'MediaContainer': {
            'Dvr': [
              {'key': '1'},
            ],
          },
        });
      }
      if (req.url.path == '/livetv/dvrs/1/channels') {
        return json({
          'MediaContainer': {
            'Channel': [
              {'key': '/livetv/dvrs/1/channels/4f2a', 'title': 'BBC One'},
            ],
          },
        });
      }
      return json({
        'MediaContainer': {
          'Video': [
            {
              'ratingKey': 'a1',
              'title': 'The News',
              'type': 'episode',
              'summary': 'At six.',
            },
          ],
        },
      });
    });

    final programs = await c.livePrograms(server);

    expect(asked, [
      '/livetv/dvrs',
      '/livetv/dvrs/1/channels',
      '/livetv/dvrs/1/channels/4f2a/all',
    ]);
    expect(programs.single.name, 'The News');
    expect(programs.single.overview, 'At six.');
  });

  test('playing a channel tunes it and plays the session it opens', () async {
    late http.Request tune;
    final c = client((req) async {
      tune = req;
      return json({
        'MediaContainer': {
          'Metadata': [
            {
              'Media': [
                {
                  'Part': [
                    {'key': '/livetv/sessions/s1/base/index.m3u8'},
                  ],
                },
              ],
            },
          ],
        },
      });
    });

    final target = await c.playbackTarget(
      server,
      '/livetv/dvrs/1/channels/4f2a',
    );

    expect(tune.method, 'PUT');
    expect(tune.url.path, '/livetv/dvrs/1/channels/4f2a/tune');
    expect(tune.headers['X-Plex-Token'], 'tok-123');
    expect(target.hls, isTrue);
    expect(
      target.url,
      'http://10.0.0.5:32400/livetv/sessions/s1/base/index.m3u8'
      '?X-Plex-Token=tok-123',
    );
  });

  test('a tuner that answers with no stream says so', () async {
    final c = client(
      (req) async => json({'MediaContainer': <String, Object?>{}}),
    );

    expect(
      () => c.playbackTarget(server, '/livetv/dvrs/1/channels/4f2a'),
      throwsA(
        isA<MediaServerException>().having(
          (e) => e.message,
          'message',
          contains('no stream'),
        ),
      ),
    );
  });

  test('a channel picture hangs off the channel path', () {
    final c = client((req) async => json({}));

    final uri = c.imageUrl('/livetv/dvrs/1/channels/4f2a', width: 128);

    expect(uri.queryParameters['url'], '/livetv/dvrs/1/channels/4f2a/thumb');
    expect(uri.queryParameters['width'], '128');
  });

  test('a library item picture still comes from its rating key', () {
    final c = client((req) async => json({}));

    expect(
      c.imageUrl('12345').queryParameters['url'],
      '/library/metadata/12345/thumb',
    );
  });
}
