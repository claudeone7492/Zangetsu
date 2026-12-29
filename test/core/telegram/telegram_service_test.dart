import 'package:flutter_test/flutter_test.dart';
import 'package:watch_app/core/telegram/telegram_bridge.dart';
import 'package:watch_app/core/telegram/telegram_service.dart';
import 'package:watch_app/core/telegram/telegram_source.dart';
import 'package:watch_app/core/telegram/telegram_web.dart';

TelegramStream stream(int id, {String title = 'Video'}) => TelegramStream(
  title: title,
  url: 'https://cdn/$id.mp4',
  pageUrl: 'https://t.me/films/$id',
  messageId: id,
);

final _nativeStream = stream(500, title: 'Native');
final _webStream = stream(400, title: 'Web');

class _FakeBridge extends TelegramBridge {
  _FakeBridge({
    this.available = false,
    this.streams = const [],
    this.error,
    this.onCall,
  });

  final bool available;
  final List<TelegramStream> streams;
  final Object? error;
  final List<TelegramStream> Function(int? before, String? query)? onCall;
  final List<({int? before, String? query})> calls = [];

  @override
  Future<bool> isAvailable() async => available;

  /// The native path is gated on a signed-in client; these tests are about the
  /// native-first ordering, so the fake reports one.
  @override
  Future<String> authState() async => 'ready';

  @override
  Future<List<TelegramStream>> resolveChannel(
    String channel, {
    int? limit,
    int? messageId,
    int? before,
    String? query,
  }) async {
    calls.add((before: before, query: query));
    if (error != null) throw error!;
    return onCall?.call(before, query) ?? streams;
  }
}

class _FakeWeb extends TelegramWebClient {
  _FakeWeb(this.pages);

  /// Keyed by the `before` cursor; null is the newest page.
  final Map<int?, List<TelegramStream>> pages;
  final List<int?> befores = [];

  int get calls => befores.length;

  @override
  Future<List<TelegramStream>> browse(
    TelegramTarget target, {
    int? limit,
    int? before,
  }) async {
    befores.add(before);
    return pages[before] ?? const [];
  }
}

void main() {
  test('uses the native path when it has streams', () async {
    final web = _FakeWeb(const {});
    final service = TelegramService(
      bridge: _FakeBridge(available: true, streams: [_nativeStream]),
      web: web,
    );

    final page = await service.browse('@films');

    expect(page.backend, TelegramBackend.native);
    expect(page.streams.single.title, 'Native');
    expect(web.calls, 0);
  });

  test('falls back to the web preview when native is unavailable', () async {
    final web = _FakeWeb({null: [_webStream]});
    final service = TelegramService(bridge: _FakeBridge(), web: web);

    final page = await service.browse('https://t.me/films');

    expect(page.backend, TelegramBackend.web);
    expect(page.streams.single.title, 'Web');
    expect(page.target.channel, 'films');
  });

  test('falls back to the web preview when native fails', () async {
    final web = _FakeWeb({null: [_webStream]});
    final service = TelegramService(
      bridge: _FakeBridge(
        available: true,
        error: const TelegramException('TDLib said no'),
      ),
      web: web,
    );

    final page = await service.browse('@films');

    expect(page.backend, TelegramBackend.web);
    expect(web.calls, 1);
  });

  test('falls back when native returns an empty page', () async {
    final web = _FakeWeb({null: [_webStream]});
    final service = TelegramService(
      bridge: _FakeBridge(available: true),
      web: web,
    );

    final page = await service.browse('@films');

    expect(page.backend, TelegramBackend.web);
  });

  test('rejects something that is not a Telegram channel', () async {
    final service = TelegramService(bridge: _FakeBridge(), web: _FakeWeb(const {}));
    await expectLater(
      service.browse('https://example.com/films'),
      throwsA(isA<TelegramException>()),
    );
    expect(() => service.videos('https://example.com/films'), throwsA(isA<TelegramException>()));
  });

  group('paging', () {
    test('walks older posts by the last id, and stops on an empty page', () async {
      final web = _FakeWeb({
        null: [stream(100), stream(99)],
        99: [stream(98), stream(97)],
        97: const [],
      });
      final service = TelegramService(bridge: _FakeBridge(), web: web);
      final list = service.videos('@films');

      expect((await list.more()).map((s) => s.messageId), [100, 99]);
      expect(list.done, isFalse);
      expect((await list.more()).map((s) => s.messageId), [98, 97]);
      expect(list.done, isFalse);
      expect(await list.more(), isEmpty);
      expect(list.done, isTrue);
      expect(web.befores, [null, 99, 97]);
    });

    test('never repeats a stream the preview listed twice', () async {
      final web = _FakeWeb({
        null: [stream(100), stream(99)],
        99: [stream(99), stream(98)],
      });
      final service = TelegramService(bridge: _FakeBridge(), web: web);
      final list = service.videos('@films');

      expect((await list.more()).length, 2);
      expect((await list.more()).map((s) => s.messageId), [98]);
    });

    test('reads on past a page that holds no video', () async {
      final web = _FakeWeb({
        null: const [],
        100: [stream(99)],
      });
      final service = TelegramService(bridge: _FakeBridge(), web: web);
      final list = service.videos('@films');

      // An empty newest page ends the preview read; nothing older is asked.
      expect(await list.more(), isEmpty);
      expect(list.done, isTrue);
      expect(web.befores, [null]);
    });

    test('stops when the backend cannot report post ids', () async {
      final web = _FakeWeb({
        null: const [
          TelegramStream(title: 'No id', url: 'https://cdn/a.mp4'),
        ],
      });
      final service = TelegramService(bridge: _FakeBridge(), web: web);
      final list = service.videos('@films');

      expect((await list.more()).length, 1);
      expect(list.done, isTrue);
      expect(web.calls, 1);
    });

    test('the preview search filters the posts it can read', () async {
      final web = _FakeWeb({
        null: [stream(100, title: 'Dune part two'), stream(99, title: 'Arrival')],
      });
      final service = TelegramService(bridge: _FakeBridge(), web: web);
      final list = service.videos('@films', query: 'dune');

      final found = await list.more();
      expect(found.map((s) => s.title), ['Dune part two']);
      // The filtered page still has a cursor, so scrolling can find more.
      expect(list.done, isFalse);
    });

    test('native search asks TDLib and does not fall back', () async {
      final bridge = _FakeBridge(
        available: true,
        onCall: (before, query) =>
            query == null ? const [] : [stream(700, title: 'Dune')],
      );
      final web = _FakeWeb({null: [_webStream]});
      final service = TelegramService(bridge: bridge, web: web);

      final found = await service.videos('@films', query: 'dune').more();

      expect(found.single.messageId, 700);
      expect(bridge.calls.single.query, 'dune');
      expect(web.calls, 0, reason: 'a native answer is authoritative');
    });

    test('native paging passes the cursor from the previous page', () async {
      // A full page, because a short native page is how TDLib says "that was
      // the last of it" (it fills to the limit unless the history ran out).
      List<TelegramStream> full(int newest) =>
          [for (var i = 0; i < kTelegramPageSize; i++) stream(newest - i)];
      final bridge = _FakeBridge(
        available: true,
        onCall: (before, query) => switch (before) {
          null => full(100),
          61 => full(60),
          _ => const <TelegramStream>[],
        },
      );
      final service = TelegramService(bridge: bridge, web: _FakeWeb(const {}));
      final list = service.videos('@films');

      final first = await list.more();
      expect(first.first.messageId, 100);
      expect(first.last.messageId, 61);
      final second = await list.more();
      expect(second.first.messageId, 60);
      expect(bridge.calls.map((c) => c.before), [null, 61]);
      expect(list.done, isFalse);
    });

    test('a native page shorter than the limit ends the list', () async {
      final bridge = _FakeBridge(
        available: true,
        streams: [stream(100)],
      );
      final service = TelegramService(bridge: bridge, web: _FakeWeb(const {}));
      final list = service.videos('@films');

      await list.more();
      expect(list.done, isTrue);
    });
  });
}
