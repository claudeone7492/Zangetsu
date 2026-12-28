import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/supabase/supabase_service.dart';
import 'party_social.dart';

/// A post is worth reading for two days: a lounge's feed is what happened
/// around a watch night, not an archive.
const feedLifetime = Duration(hours: 48);

/// How many posts one lounge keeps on a device, newest first.
const feedKeep = 50;

/// One post in a lounge's feed.
///
/// A post can be a note, or a note *about* something — the title the lounge is
/// watching, carried as a name and a poster so the feed still reads after the
/// title has left the catalogue.
class FeedPost {
  const FeedPost({
    required this.id,
    required this.from,
    required this.fromName,
    required this.body,
    required this.at,
    this.title,
    this.cover,
  });

  final String id;
  final String from;
  final String fromName;
  final String body;
  final DateTime at;
  final String? title;
  final String? cover;

  bool get mine => from == PartySocial.me.value?.id;

  bool expiredAt(DateTime now) => now.difference(at) > feedLifetime;

  Map<String, Object?> toJson() => {
    'id': id,
    'from': from,
    'fromName': fromName,
    'body': body,
    'at': at.millisecondsSinceEpoch,
    if (title != null && title!.isNotEmpty) 'title': title,
    if (cover != null && cover!.isNotEmpty) 'cover': cover,
  };

  static FeedPost? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final id = raw['id'] as String?;
    final from = raw['from'] as String?;
    final body = raw['body'] as String?;
    final at = (raw['at'] as num?)?.toInt();
    if (id == null || from == null || body == null || at == null) return null;
    if (body.trim().isEmpty) return null;
    return FeedPost(
      id: id,
      from: from,
      fromName: (raw['fromName'] as String?)?.trim() ?? '',
      body: body.trim(),
      at: DateTime.fromMillisecondsSinceEpoch(at),
      title: raw['title'] as String?,
      cover: raw['cover'] as String?,
    );
  }
}

/// One lounge's feed, as this device remembers it.
///
/// Broadcast carries no history, so what makes a post survive the app being
/// closed is this log: every post — the ones you sent and the ones you heard —
/// is written here, pruned to [feedLifetime] and [feedKeep].
class FeedLog {
  FeedLog(this.code);

  final String code;
  final List<FeedPost> posts = [];

  static String keyFor(String code) =>
      'party.feed.${code.trim().toUpperCase()}';

  /// Adds [p] unless it is already here (realtime can deliver twice) or too
  /// old, keeping the list newest first and no longer than [feedKeep].
  /// Answers whether the log changed.
  bool add(FeedPost p, {DateTime? now}) {
    final at = now ?? DateTime.now();
    if (p.expiredAt(at)) return false;
    if (posts.any((e) => e.id == p.id)) return false;
    posts.add(p);
    posts.sort((a, b) => b.at.compareTo(a.at));
    if (posts.length > feedKeep) posts.removeRange(feedKeep, posts.length);
    return true;
  }

  /// Drops everything past [feedLifetime]. Answers whether anything went.
  bool prune({DateTime? now}) {
    final at = now ?? DateTime.now();
    final before = posts.length;
    posts.removeWhere((p) => p.expiredAt(at));
    return posts.length != before;
  }

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(keyFor(code));
    if (raw == null || raw.isEmpty) return;
    try {
      final list = jsonDecode(raw) as List;
      posts
        ..clear()
        ..addAll([for (final entry in list) ?FeedPost.fromJson(entry)]);
      prune();
      posts.sort((a, b) => b.at.compareTo(a.at));
    } on FormatException {
      posts.clear();
    }
  }

  Future<void> save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      keyFor(code),
      jsonEncode([for (final p in posts) p.toJson()]),
    );
  }
}

/// Posts to, and listens on, a lounge's feed channel.
///
/// The channel is named by the room code, so everyone in the lounge computes
/// the same one without asking. Nothing is stored on the server: the posts are
/// broadcast, and each install keeps its own copy in a [FeedLog].
class PartyFeed {
  PartyFeed(this._sb, this.code, {FeedLog? log}) : log = log ?? FeedLog(code);

  final SupabaseService _sb;
  final String code;
  final FeedLog log;

  /// Newest first, and the widget-facing truth: set from the log on [open],
  /// then kept current by what arrives. A late reader of a live lounge sees
  /// what their device heard, which is the only history broadcast allows.
  final ValueNotifier<List<FeedPost>> posts = ValueNotifier(const []);

  RealtimeChannel? _channel;
  final _incoming = StreamController<FeedPost>.broadcast();

  Stream<FeedPost> get incoming => _incoming.stream;

  static String channelFor(String code) => 'feed:${code.trim().toUpperCase()}';

  /// Loads the local log and joins the lounge's channel.
  Future<void> open() async {
    await log.load();
    posts.value = List.unmodifiable(log.posts);
    final me = PartySocial.me.value;
    if (me == null) return;
    final channel = _sb.client.channel(channelFor(code));
    _channel = channel;
    channel.onBroadcast(
      event: 'post',
      callback: (payload) {
        final post = FeedPost.fromJson(payload);
        if (post == null) return;
        if (post.from == me.id) return; // our own post, already in the log
        if (PartySocial.isBlocked(PartySocial.codeFor(post.from))) return;
        if (!log.add(post)) return;
        posts.value = List.unmodifiable(log.posts);
        unawaited(log.save());
        _incoming.add(post);
      },
    );
    final token = _sb.client.auth.currentSession?.accessToken;
    if (token != null && token.isNotEmpty) {
      unawaited(_sb.client.realtime.setAuth(token));
    }
    channel.subscribe();
  }

  /// Sends a post and writes it to the log. Answers whether it went out; a
  /// post that could not be sent is not remembered, because on the sender's
  /// screen a post that nobody received would read as a conversation.
  Future<bool> post(String body, {String? title, String? cover}) async {
    final me = PartySocial.me.value;
    final channel = _channel;
    final trimmed = body.trim();
    if (me == null || channel == null || trimmed.isEmpty) return false;
    final post = FeedPost(
      id: '${me.id}-${DateTime.now().microsecondsSinceEpoch}',
      from: me.id,
      fromName: me.name,
      body: trimmed,
      at: DateTime.now(),
      title: title,
      cover: cover,
    );
    try {
      await channel.sendBroadcastMessage(event: 'post', payload: post.toJson());
    } catch (_) {
      return false;
    }
    if (log.add(post)) {
      posts.value = List.unmodifiable(log.posts);
      await log.save();
    }
    return true;
  }

  Future<void> close() async {
    await _incoming.close();
    final channel = _channel;
    _channel = null;
    if (channel != null) await _sb.client.removeChannel(channel);
  }
}
