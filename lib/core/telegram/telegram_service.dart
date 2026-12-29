import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import 'telegram_bridge.dart';
import 'telegram_proxy.dart';
import 'telegram_source.dart';
import 'telegram_video_feed.dart';
import 'telegram_web.dart';

/// Which path produced a channel's streams.
enum TelegramBackend { native, web }

/// How many posts one page asks for. The same 40 VyseTV reads per page, so a
/// chat whose posts are mostly text still fills a screen of cards.
const int kTelegramPageSize = 40;

/// A channel's current page of playable items.
@immutable
class TelegramChannelPage {
  const TelegramChannelPage({
    required this.target,
    required this.streams,
    required this.backend,
    this.lastPage = false,
  });

  final TelegramTarget target;
  final List<TelegramStream> streams;
  final TelegramBackend backend;

  /// Whether the backend has nothing older to give. A preview page that came
  /// back empty is the end; a native page shorter than the limit is the end.
  final bool lastPage;
}

/// Browses a public channel, native first and web second.
///
/// The native bridge (TDLib) is the path that can read private channels and
/// full history, and it needs a sign-in. When it is absent — every desktop
/// build — or signed out, the public web preview still lists the channel's
/// posts. A native failure falls through rather than hiding a public channel
/// the preview can read.
class TelegramService {
  TelegramService({TelegramBridge? bridge, TelegramWebClient? web})
    : _bridge = bridge ?? TelegramBridge(),
      _web = web ?? TelegramWebClient();

  final TelegramBridge _bridge;
  final TelegramWebClient _web;

  /// Whether this build has the TDLib client at all.
  Future<bool> nativeAvailable() => _bridge.isAvailable();

  /// The TDLib login state (`idle`, `waitPhone`, `waitCode`, `ready`, …).
  Future<String> authState() => _bridge.authState();

  Future<String?> unavailableReason() => _bridge.unavailableReason();

  Future<String> setCredentials(String apiId, String apiHash) =>
      _bridge.setCredentials(apiId, apiHash);

  Future<String> submitPhone(String phone) => _bridge.submitPhone(phone);

  Future<String> submitCode(String code) => _bridge.submitCode(code);

  Future<String> submitPassword(String password) =>
      _bridge.submitPassword(password);

  Future<String> submitRegistration(String first, String last) =>
      _bridge.submitRegistration(first, last);

  Future<void> signOut() => _bridge.signOut();

  /// Applies a proxy, or clears it when [proxy] is null.
  Future<bool> setProxy(TgProxy? proxy) => _bridge.setProxy(proxy);

  /// One page, for callers that only want the newest list (a channel card, a
  /// `t.me` link opened from Search).
  Future<TelegramChannelPage> browse(String raw, {int? limit}) async {
    final target = _targetOf(raw);
    return _page(target, limit: limit);
  }

  /// A paged list of a channel's videos, which is what the chat page scrolls.
  ///
  /// [query] searches inside the chat: the native client asks TDLib for its
  /// own matching messages, and the preview filters the posts it can read.
  TgVideoList videos(String raw, {String query = ''}) {
    final target = _targetOf(raw);
    return _TelegramChannelVideos(_page, target, query.trim());
  }

  TelegramTarget _targetOf(String raw) {
    final target = TelegramTarget.parse(raw);
    if (target == null) {
      throw const TelegramException('That is not a Telegram channel');
    }
    return target;
  }

  Future<TelegramChannelPage> _page(
    TelegramTarget target, {
    int? limit,
    int? before,
    String query = '',
  }) async {
    final pageSize = limit ?? kTelegramPageSize;
    final native = await _bridge.isAvailable() && await _bridge.authState() == 'ready';
    if (native) {
      try {
        final streams = await _bridge.resolveChannel(
          target.channel,
          limit: pageSize,
          messageId: target.messageId,
          before: before,
          query: query.isEmpty ? null : query,
        );
        // A search that found nothing is an answer, not a reason to ask the
        // preview for its own (much narrower) idea of the chat.
        if (streams.isNotEmpty || query.isNotEmpty) {
          return TelegramChannelPage(
            target: target,
            streams: streams,
            backend: TelegramBackend.native,
            lastPage: streams.length < pageSize,
          );
        }
      } on TelegramUnavailable {
        // The channel is not there after all; use the preview.
      } on TelegramException {
        // A native failure must not hide a channel the preview can read.
      }
    }

    final page = await _web.browse(target, before: before);
    final streams = query.isEmpty
        ? page
        : page.where((stream) => _matches(stream, query)).toList();
    return TelegramChannelPage(
      target: target,
      streams: limit != null && limit > 0 && streams.length > limit
          ? streams.sublist(0, limit)
          : streams,
      backend: TelegramBackend.web,
      // The preview always returns the same-sized page until it runs out, so
      // only an empty page ends it.
      lastPage: page.isEmpty,
    );
  }

  static bool _matches(TelegramStream stream, String query) {
    final needle = query.toLowerCase();
    return stream.title.toLowerCase().contains(needle) ||
        (stream.pageUrl ?? '').toLowerCase().contains(needle);
  }
}

/// A channel read page by page, oldest cursor last.
///
/// A page of posts can hold no video at all (a channel of PDFs, a chat of
/// chatter), so one [more] reads on a little rather than handing the screen an
/// empty page while there is more to find — the same "read on" limit VyseTV
/// uses.
class _TelegramChannelVideos implements TgVideoList {
  _TelegramChannelVideos(this._page, this._target, this._query);

  final Future<TelegramChannelPage> Function(
    TelegramTarget target, {
    int? limit,
    int? before,
    String query,
  })
  _page;
  final TelegramTarget _target;
  final String _query;

  final Set<String> _seen = <String>{};
  int _before = 0;
  bool _done = false;

  @override
  bool get done => _done;

  @override
  Future<List<TelegramStream>> more() async {
    final out = <TelegramStream>[];
    for (var pages = 0; pages < 4 && !_done; pages++) {
      final page = await _page(
        _target,
        before: _before == 0 ? null : _before,
        query: _query,
      );
      _advance(page);
      for (final stream in page.streams) {
        if (_seen.add(stream.url)) out.add(stream);
      }
      if (out.isNotEmpty) return out;
    }
    return out;
  }

  /// Moves the cursor back to the oldest post this page held.
  void _advance(TelegramChannelPage page) {
    if (page.lastPage) _done = true;
    final ids = [
      for (final stream in page.streams)
        if ((stream.messageId ?? 0) > 0) stream.messageId!,
    ];
    if (ids.isEmpty) {
      // Nothing to page by: another call would ask the same question again.
      _done = true;
      return;
    }
    final oldest = ids.reduce(math.min);
    // The cursor only ever moves to older posts; anything else would ask the
    // backend for the page it just gave us.
    if (_before != 0 && oldest >= _before) {
      _done = true;
      return;
    }
    _before = oldest;
  }
}
