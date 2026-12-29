import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:watch_app/core/media_server/jellyfin_client.dart';
import 'package:watch_app/core/media_server/media_server_models.dart';
import 'package:watch_app/core/models/video_source.dart';
import 'package:watch_app/core/playback/resume_store.dart';
import 'package:watch_app/features/media_servers/media_server_play.dart';

/// The play route is the last line between the progress seam and a working
/// feature: the object built here is the one the player reports through. These
/// answer from a socket on loopback, so the media source id is the one a real
/// playback-info response gave, not one a test made up.
void main() {
  late HttpServer server;
  late String baseUrl;

  /// Path → response body, filled per test.
  late Map<String, Object?> routes;

  setUp(() async {
    routes = {};
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    baseUrl = 'http://127.0.0.1:${server.port}';
    server.listen((request) async {
      await utf8.decodeStream(request);
      final body = routes[request.uri.path];
      if (body == null) {
        request.response.statusCode = 404;
      } else {
        request.response.headers.contentType = ContentType.json;
        request.response.write(jsonEncode(body));
      }
      await request.response.close();
    });
  });

  tearDown(() async {
    await server.close(force: true);
  });

  MediaServer home() => MediaServer(
    id: 'srv1',
    kind: MediaServerKind.jellyfin,
    name: 'Home',
    url: baseUrl,
    userId: 'u1',
    userName: 'bob',
    token: 'tok',
  );

  JellyfinClient api() =>
      JellyfinClient(baseUrl: baseUrl, deviceId: 'dev-1', token: 'tok');

  test('a played item reports through the media source the server gave', () async {
    routes['/Items/m1/PlaybackInfo'] = {
      'MediaSources': [
        {'Id': 'ms2', 'Container': 'mp4', 'SupportsDirectPlay': true},
      ],
    };

    final play = await prepareMediaServerPlay(
      server: home(),
      item: const MediaItem(id: 'm1', name: 'Arrival', type: 'Movie'),
      client: api(),
    );

    expect(play.progress.mediaSourceId, 'ms2');
    expect(play.progress.item.id, 'm1');
    expect(play.progress.server.id, 'srv1');
    expect(Uri.parse(play.source.url).path, '/Videos/m1/stream');
    expect(play.source.container, SourceContainer.unknown);
    expect(play.title, 'Arrival');
  });

  test('a transcoded item reports the source it is actually streaming', () async {
    routes['/Items/m2/PlaybackInfo'] = {
      'MediaSources': [
        {'Id': 'ms9', 'Container': 'mkv', 'SupportsDirectPlay': true},
      ],
    };

    final play = await prepareMediaServerPlay(
      server: home(),
      item: const MediaItem(id: 'm2', name: 'Dune', type: 'Movie'),
      client: api(),
    );

    expect(Uri.parse(play.source.url).path, '/Videos/m2/master.m3u8');
    expect(play.source.container, SourceContainer.hls);
    expect(play.progress.mediaSourceId, 'ms9');
  });

  test('the player it opens is handed that same seam', () async {
    routes['/Items/m1/PlaybackInfo'] = {
      'MediaSources': [
        {'Id': 'ms2', 'Container': 'mp4', 'SupportsDirectPlay': true},
      ],
    };

    final play = await prepareMediaServerPlay(
      server: home(),
      item: const MediaItem(id: 'm1', name: 'Arrival', type: 'Movie'),
      client: api(),
    );

    // What the player is actually constructed with at the call site, read off
    // the widget rather than inferred: delete the progress: line and this fails.
    final player = mediaServerPlayer(play, resume: ResumeStore());
    expect(player.progress, same(play.progress));
    expect(player.progress?.mediaSourceId, 'ms2');
    expect(player.progress?.item.id, 'm1');
    expect(player.initialSource?.url, play.source.url);
  });

  test('a server item reaches the player with no catalogue identity', () async {
    // Upstream calls this "outside playback": something the catalogue never
    // heard of still plays, but it must not reach history, trackers or a party
    // room. The player records each of those off identity it is handed, so the
    // proof is that it is handed none: no WatchHistory, no tracker ids, and a
    // stand-in source id rather than a real one.
    routes['/Items/m1/PlaybackInfo'] = {
      'MediaSources': [
        {'Id': 'ms1', 'Container': 'mp4', 'SupportsDirectPlay': true},
      ],
    };

    final play = await prepareMediaServerPlay(
      server: home(),
      item: const MediaItem(id: 'm1', name: 'Arrival', type: 'Movie'),
      client: api(),
    );
    final player = mediaServerPlayer(play, resume: ResumeStore());

    expect(player.history, isNull, reason: 'Continue Watching stays untouched');
    expect(player.malId, isNull);
    expect(player.tmdbId, isNull);
    expect(player.imdbId, isNull);
    expect(player.sourceId, 'media_server');
    expect(player.showTitle, 'Arrival');
  });

  test('the queue becomes the episodes the player pages through', () async {
    routes['/Items/e1/PlaybackInfo'] = {
      'MediaSources': [
        {'Id': 'ms3', 'Container': 'mp4', 'SupportsDirectPlay': true},
      ],
    };

    final play = await prepareMediaServerPlay(
      server: home(),
      item: const MediaItem(
        id: 'e1',
        name: 'Good News About Hell',
        type: 'Episode',
        seriesName: 'Severance',
        seasonNumber: 1,
        episodeNumber: 1,
      ),
      client: api(),
      queue: const [
        MediaItem(
          id: 'e1',
          name: 'Good News About Hell',
          type: 'Episode',
          seasonNumber: 1,
          episodeNumber: 1,
        ),
        MediaItem(
          id: 'e2',
          name: 'Half Loop',
          type: 'Episode',
          seasonNumber: 1,
          episodeNumber: 2,
        ),
      ],
    );

    expect([for (final episode in play.episodes) episode.id], ['e1', 'e2']);
    expect(play.episodes.last.season, 1);
    expect(play.episodes.last.number, 2);
    expect(play.title, 'Severance');
    expect(play.progress.mediaSourceId, 'ms3');
  });
}
