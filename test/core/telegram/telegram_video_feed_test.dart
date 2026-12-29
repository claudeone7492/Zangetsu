import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:watch_app/core/telegram/telegram_source.dart';
import 'package:watch_app/core/telegram/telegram_video_feed.dart';

TelegramStream stream(int id) => TelegramStream(
  title: 'Video $id',
  url: 'https://cdn/$id.mp4',
  messageId: id,
);

/// A list that hands out prepared pages, one per [more].
class _List extends TgVideoList {
  _List(this.pages, {this.gate});

  final List<List<TelegramStream>> pages;
  final Completer<void>? gate;
  int calls = 0;
  bool _done = false;

  @override
  bool get done => _done;

  @override
  Future<List<TelegramStream>> more() async {
    calls++;
    if (gate != null) await gate!.future;
    final index = calls - 1;
    if (index >= pages.length) {
      _done = true;
      return const [];
    }
    if (index == pages.length - 1) _done = true;
    return pages[index];
  }
}

void main() {
  test('a start reads the first page by itself', () async {
    final feed = TgVideoFeed();
    final list = _List([
      [stream(3), stream(2)],
    ]);

    feed.start(list);
    expect(feed.loading, isTrue);
    await pumpEventQueue();

    expect(feed.videos.map((v) => v.messageId), [3, 2]);
    expect(feed.loading, isFalse);
    expect(feed.started, isTrue);
  });

  test('more is a no-op while loading, done, or after an error', () async {
    final gate = Completer<void>();
    final list = _List([
      [stream(2)],
    ], gate: gate);
    final feed = TgVideoFeed();
    feed.start(list);

    await feed.more();
    expect(list.calls, 1, reason: 'the first page is still in flight');

    gate.complete();
    await pumpEventQueue();
    expect(feed.done, isTrue);

    await feed.more();
    expect(list.calls, 1, reason: 'a done list is not asked again');
  });

  test('an error keeps the videos already read and retries from there', () async {
    final flaky = _Flaky();
    final feed = TgVideoFeed();
    feed.start(flaky);
    await pumpEventQueue();
    expect(feed.videos.map((v) => v.messageId), [1]);

    await feed.more();
    expect(feed.error, isNotNull);
    expect(feed.videos.map((v) => v.messageId), [1],
        reason: 'the page already on screen survives the failure');
    expect(feed.done, isFalse);

    feed.retry();
    await pumpEventQueue();
    expect(feed.error, isNull);
    expect(feed.videos.map((v) => v.messageId), [1, 3]);
    expect(flaky.calls, 3);
  });

  test('a search started mid-flight drops the page that was in the air', () async {
    final slow = Completer<void>();
    final first = _List([
      [stream(1)],
    ], gate: slow);
    final feed = TgVideoFeed();

    feed.start(first);
    await pumpEventQueue();
    expect(feed.run, 1);

    // The viewer typed a new query: a new list, and a new run.
    feed.start(_List([
      [stream(50)],
    ]));
    expect(feed.run, 2);

    slow.complete();
    await pumpEventQueue();

    expect(feed.videos.map((v) => v.messageId), [50]);
  });

  test('an empty first page reports empty, not loading', () async {
    final feed = TgVideoFeed();
    feed.start(_List(const []));
    await pumpEventQueue();

    expect(feed.isEmpty, isTrue);
    expect(feed.videos, isEmpty);
  });

  test('a null list clears the feed', () async {
    final feed = TgVideoFeed();
    feed.start(_List([
      [stream(1)],
    ]));
    await pumpEventQueue();
    feed.start(null);

    expect(feed.videos, isEmpty);
    expect(feed.done, isTrue);
    expect(feed.started, isFalse);
  });
}

/// Pages once, fails on the second call, then answers again.
class _Flaky extends TgVideoList {
  int calls = 0;

  @override
  bool get done => false;

  @override
  Future<List<TelegramStream>> more() async {
    calls++;
    if (calls == 2) throw const TelegramException('Telegram said no');
    return [stream(calls)];
  }
}
