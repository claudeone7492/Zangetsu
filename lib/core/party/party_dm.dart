import 'dart:async';
import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/supabase/supabase_service.dart';
import 'chat_quote.dart';
import 'party_social.dart';

/// A message lasts a day, as it does upstream: Party is for arranging a watch
/// tonight, not for an inbox.
const dmLifetime = Duration(hours: 24);

/// One direct message.
class DmMessage {
  const DmMessage({
    required this.id,
    required this.from,
    required this.to,
    required this.body,
    required this.at,
    this.replyTo,
  });

  final String id;
  final String from;
  final String to;
  final String body;
  final DateTime at;

  /// The message this one answers, copied at send time so the reply still
  /// makes sense once the original has expired.
  final ChatQuote? replyTo;

  bool get mine => from == PartySocial.me.value?.id;

  bool expiredAt(DateTime now) => now.difference(at) > dmLifetime;

  Map<String, Object?> toJson() => {
    'id': id,
    'from': from,
    'to': to,
    'body': body,
    'at': at.millisecondsSinceEpoch,
    if (replyTo != null) 'replyTo': replyTo!.toJson(),
  };

  static DmMessage? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final id = raw['id'] as String?;
    final from = raw['from'] as String?;
    final to = raw['to'] as String?;
    final body = raw['body'] as String?;
    final at = (raw['at'] as num?)?.toInt();
    if (id == null ||
        from == null ||
        to == null ||
        body == null ||
        at == null) {
      return null;
    }
    return DmMessage(
      id: id,
      from: from,
      to: to,
      body: body,
      at: DateTime.fromMillisecondsSinceEpoch(at),
      replyTo: ChatQuote.fromJson(raw['replyTo']),
    );
  }
}

/// One conversation, persisted on this device so a message survives the app
/// being closed, and pruned to [dmLifetime] on the way in and out.
class DmThread {
  DmThread(this.pairId);

  final String pairId;
  final List<DmMessage> messages = [];

  static String keyFor(String a, String b) =>
      a.compareTo(b) < 0 ? 'party.dm.${a}_$b' : 'party.dm.${b}_$a';

  static DmThread forPair(String a, String b) => DmThread(keyFor(a, b));

  /// Adds [m] unless it is already here (realtime can deliver twice) or older
  /// than a day, and answers whether the list changed.
  bool add(DmMessage m, {DateTime? now}) {
    final at = now ?? DateTime.now();
    if (m.expiredAt(at)) return false;
    if (messages.any((e) => e.id == m.id)) return false;
    messages.add(m);
    messages.sort((x, y) => x.at.compareTo(y.at));
    return true;
  }

  /// Drops everything older than a day.
  bool prune({DateTime? now}) {
    final at = now ?? DateTime.now();
    final before = messages.length;
    messages.removeWhere((m) => m.expiredAt(at));
    return messages.length != before;
  }

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(pairId);
    if (raw == null || raw.isEmpty) return;
    try {
      final list = jsonDecode(raw) as List;
      messages
        ..clear()
        ..addAll([for (final entry in list) ?DmMessage.fromJson(entry)]);
      prune();
    } on FormatException {
      messages.clear();
    }
  }

  Future<void> save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      pairId,
      jsonEncode([for (final m in messages) m.toJson()]),
    );
  }
}

/// Sends and receives DMs over a per-pair Supabase broadcast channel.
///
/// The channel name is the two ids sorted, so both ends compute the same one
/// without either asking the other. Broadcast carries no history: what makes a
/// message survive is [DmThread], written locally by each side.
class PartyDm {
  PartyDm(this._sb, {this.thread});

  final SupabaseService _sb;
  final DmThread? thread;

  RealtimeChannel? _channel;
  final _incoming = StreamController<DmMessage>.broadcast();

  Stream<DmMessage> get incoming => _incoming.stream;

  static String channelFor(String a, String b) {
    final ids = [a, b]..sort();
    return 'dm:${ids.first}_${ids.last}';
  }

  Future<void> open(String peerId) async {
    final me = PartySocial.me.value;
    if (me == null) return;
    final channel = _sb.client.channel(channelFor(me.id, peerId));
    _channel = channel;
    channel.onBroadcast(
      event: 'dm',
      callback: (payload) {
        final message = DmMessage.fromJson(payload);
        if (message == null || message.to != me.id) return;
        if (PartySocial.isBlocked(PartySocial.codeFor(message.from))) return;
        _incoming.add(message);
      },
    );
    final token = _sb.client.auth.currentSession?.accessToken;
    if (token != null && token.isNotEmpty) {
      unawaited(_sb.client.realtime.setAuth(token));
    }
    channel.subscribe();
  }

  Future<bool> send(String peerId, String body, {ChatQuote? quote}) async {
    final me = PartySocial.me.value;
    final trimmed = body.trim();
    final channel = _channel;
    if (me == null || trimmed.isEmpty || channel == null) return false;
    final message = DmMessage(
      id: '${me.id}-${DateTime.now().microsecondsSinceEpoch}',
      from: me.id,
      to: peerId,
      body: trimmed,
      at: DateTime.now(),
      replyTo: quote,
    );
    try {
      await channel.sendBroadcastMessage(
        event: 'dm',
        payload: message.toJson(),
      );
    } catch (_) {
      return false;
    }
    thread?.add(message);
    await thread?.save();
    return true;
  }

  Future<void> close() async {
    await _incoming.close();
    final channel = _channel;
    _channel = null;
    if (channel != null) await _sb.client.removeChannel(channel);
  }
}
