import 'package:flutter_test/flutter_test.dart';
import 'package:watch_app/core/models/provider_info.dart';
import 'package:watch_app/core/models/video_source.dart';
import 'package:watch_app/core/youtube/youtube_gateway.dart';
import 'package:watch_app/core/youtube/youtube_provider.dart';

/// Stands in for YouTube. Every call is recorded so the tests can assert what
/// the provider asked for, and nothing here touches the network — the real
/// gateway answers a datacenter IP with the bot check, which would make an
/// integration test flaky rather than informative.
class _FakeGateway implements YoutubeGateway {
  _FakeGateway({
    List<YoutubeVideoInfo>? hits,
    this.byQuery = const {},
    this.failingQueries = const {},
    this.videoInfo,
    this.streams = const [],
  }) : hits = hits ?? const [];

  final List<YoutubeVideoInfo> hits;
  final Map<String, List<YoutubeVideoInfo>> byQuery;
  final Set<String> failingQueries;
  final YoutubeVideoInfo? videoInfo;
  final List<YoutubeRendition> streams;

  final List<({String query, int page})> searchCalls = [];
  final List<String> videoCalls = [];
  final List<String> renditionCalls = [];
  bool disposed = false;

  @override
  Future<List<YoutubeVideoInfo>> search(String query, {int page = 1}) async {
    searchCalls.add((query: query, page: page));
    if (failingQueries.contains(query)) {
      throw StateError('query failed: $query');
    }
    final own = byQuery[query];
    if (own != null) return page == 1 ? own : const [];
    return page == 1 ? hits : const [];
  }

  @override
  Future<YoutubeVideoInfo?> video(String id) async {
    videoCalls.add(id);
    return videoInfo;
  }

  @override
  Future<List<YoutubeRendition>> renditions(String id) async {
    renditionCalls.add(id);
    return streams;
  }

  @override
  void dispose() => disposed = true;
}

const _pets = YoutubeVideoInfo(
  id: 'sfnNVf8-zIM',
  title: 'Waking Up After 100 Years My Pets Rule The World Full Movie',
  author: 'Drama Channel',
  description: 'All episodes in one video.',
  duration: Duration(minutes: 172, seconds: 31),
  published: null,
  thumbnail: 'https://i.ytimg.com/vi/sfnNVf8-zIM/hqdefault.jpg',
);

void main() {
  group('videoIdOf', () {
    test('reads the native handle', () {
      expect(YoutubeProvider.videoIdOf('yt:abc123'), 'abc123');
      expect(YoutubeProvider.videoIdOf('yt:'), isNull);
    });

    test('reads pasted links, so a shared URL still opens', () {
      expect(
        YoutubeProvider.videoIdOf('https://youtu.be/abc123?t=30'),
        'abc123',
      );
      expect(
        YoutubeProvider.videoIdOf('https://www.youtube.com/watch?v=abc123'),
        'abc123',
      );
      expect(
        YoutubeProvider.videoIdOf('https://www.youtube.com/watch?v='),
        isNull,
      );
    });

    test('rejects anything that is not a YouTube handle or link', () {
      expect(YoutubeProvider.videoIdOf('https://example.com/x'), isNull);
      expect(YoutubeProvider.videoIdOf(''), isNull);
    });
  });

  group('search', () {
    test('maps hits onto catalogue rows', () async {
      final gateway = _FakeGateway(hits: const [_pets]);
      final provider = YoutubeProvider(gateway: gateway);

      final items = await provider.search('pets rule the world', 1);

      expect(gateway.searchCalls.single.query, 'pets rule the world');
      expect(items, hasLength(1));
      final item = items.single;
      expect(item.id, 'yt:sfnNVf8-zIM');
      expect(item.url, 'yt:sfnNVf8-zIM');
      expect(item.title, _pets.title);
      expect(item.cover, _pets.thumbnail);
      expect(item.sourceId, YoutubeProvider.id);
      expect(item.type, ProviderType.movie);
      expect(item.description, 'Drama Channel');
    });

    test('pages are passed through', () async {
      final gateway = _FakeGateway(hits: const [_pets]);
      final provider = YoutubeProvider(gateway: gateway);

      expect(await provider.search('pets', 2), isEmpty);
      expect(gateway.searchCalls.single.page, 2);
    });

    test('a blank query never reaches YouTube', () async {
      final gateway = _FakeGateway(hits: const [_pets]);
      final provider = YoutubeProvider(gateway: gateway);

      expect(await provider.search('   ', 1), isEmpty);
      expect(gateway.searchCalls, isEmpty);
    });
  });

  group('detail', () {
    test('a video is a one-episode title', () async {
      final gateway = _FakeGateway(videoInfo: _pets);
      final provider = YoutubeProvider(gateway: gateway);

      final detail = await provider.getDetail('yt:sfnNVf8-zIM');

      expect(gateway.videoCalls.single, 'sfnNVf8-zIM');
      expect(detail.id, 'yt:sfnNVf8-zIM');
      expect(detail.sourceId, YoutubeProvider.id);
      expect(detail.durationMins, 172);
      expect(detail.episodes, hasLength(1));
      expect(detail.episodes.single.url, 'yt:sfnNVf8-zIM');
      expect(detail.episodes.single.number, 1);
      expect(detail.episodes.single.runtimeMinutes, 172);
    });

    test(
      'an unavailable video throws instead of returning an empty shell',
      () async {
        final provider = YoutubeProvider(gateway: _FakeGateway());

        expect(() => provider.getDetail('yt:gone'), throwsA(isA<StateError>()));
      },
    );

    test('episodes stay empty when the video cannot be read', () async {
      final provider = YoutubeProvider(gateway: _FakeGateway());

      expect(await provider.getEpisodes('yt:gone'), isEmpty);
    });
  });

  group('sources', () {
    test('HLS and progressive renditions become playable sources', () async {
      final gateway = _FakeGateway(
        streams: const [
          YoutubeRendition(
            url: 'https://manifest.googlevideo.com/api/manifest/hls_variant/x',
            label: 'Auto',
            hls: true,
          ),
          YoutubeRendition(
            url: 'https://rr1.googlevideo.com/videoplayback?itag=22',
            label: '720p',
          ),
          YoutubeRendition(
            url: 'https://rr1.googlevideo.com/videoplayback?itag=18',
            label: '360p',
          ),
        ],
      );
      final provider = YoutubeProvider(gateway: gateway);

      final sources = await provider.getVideoSources('yt:sfnNVf8-zIM');

      expect(gateway.renditionCalls.single, 'sfnNVf8-zIM');
      expect(sources, hasLength(3));
      expect(sources.first.container, SourceContainer.hls);
      expect(
        sources.first.quality,
        isNull,
        reason: 'HLS adapts, no fixed rung',
      );
      expect(sources[1].container, SourceContainer.mp4);
      expect(sources[1].quality, '720p');
      expect(sources[2].quality, '360p');
      // Order is the gateway's: best first, so the player's default pick is
      // the adaptive playlist.
      expect(sources.first.url, contains('hls_variant'));
    });

    test('a non-YouTube url yields nothing rather than throwing', () async {
      final provider = YoutubeProvider(gateway: _FakeGateway());

      expect(await provider.getVideoSources('rs:123'), isEmpty);
    });
  });

  group('home', () {
    YoutubeVideoInfo video(String id) => YoutubeVideoInfo(
      id: id,
      title: 'Video $id',
      author: 'Channel $id',
      thumbnail: 'https://i.ytimg.com/vi/$id/hqdefault.jpg',
    );

    test('one row per topic, in declared order', () async {
      final topics = YoutubeProvider.homeTopics;
      final gateway = _FakeGateway(
        byQuery: {
          for (final t in topics)
            t.query: [video('${t.title}1'), video('${t.title}2')],
        },
      );
      final rows = await YoutubeProvider(gateway: gateway).getHome();

      expect(rows, isNotNull);
      expect(
        rows!.map((r) => r.title).toList(),
        topics.map((t) => t.title).toList(),
      );
      expect(rows.every((r) => r.items.length == 2), isTrue);
      expect(rows.first.items.first.url, 'yt:Movies1');
    });

    test('a topic that fails drops only its own row', () async {
      final topics = YoutubeProvider.homeTopics;
      final gateway = _FakeGateway(
        byQuery: {
          for (final t in topics) t.query: [video('${t.title}1')],
        },
        failingQueries: {topics[1].query},
      );
      final rows = await YoutubeProvider(gateway: gateway).getHome();

      expect(rows, isNotNull);
      expect(rows!.map((r) => r.title), isNot(contains(topics[1].title)));
      expect(rows, hasLength(topics.length - 1));
    });

    test('rows are capped so one topic cannot flood the page', () async {
      final topics = YoutubeProvider.homeTopics;
      final gateway = _FakeGateway(
        byQuery: {
          for (final t in topics)
            t.query: [for (var i = 0; i < 20; i++) video('${t.title}$i')],
        },
      );
      final rows = await YoutubeProvider(gateway: gateway).getHome();

      expect(rows!.first.items, hasLength(12));
    });

    test('nothing anywhere means no rows, not empty rows', () async {
      final rows = await YoutubeProvider(gateway: _FakeGateway()).getHome();

      expect(rows, isNull);
    });

    test('popular stands in with the first topic', () async {
      final gateway = _FakeGateway(
        byQuery: {
          YoutubeProvider.homeTopics.first.query: [video('a')],
        },
      );
      final items = await YoutubeProvider(gateway: gateway).popular();

      expect(
        gateway.searchCalls.single.query,
        YoutubeProvider.homeTopics.first.query,
      );
      expect(items.single.url, 'yt:a');
    });
  });

  test('info describes a video source', () async {
    final info = await YoutubeProvider(gateway: _FakeGateway()).getInfo();

    expect(info.name, 'YouTube');
    expect(info.type, ProviderType.movie);
    expect(info.baseUrl, YoutubeProvider.site);
  });
}
