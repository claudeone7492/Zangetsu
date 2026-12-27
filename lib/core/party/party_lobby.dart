import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/supabase/supabase_service.dart';
import 'party_social.dart';

/// The part of the lobby a screen drives: join, leave, and re-announce after a
/// rename. Tests stand in for it; the app uses [PartyLobby].
abstract interface class PartyLobbyChannel {
  Future<void> join();
  Future<void> leave();
  Future<void> republish();
}

/// Who is in Party right now.
///
/// One shared channel, `party:lobby`, carries every install's presence: their
/// id, their name and their friend code. There is no table behind it and
/// nothing is stored — a friend shows as online while the app is open, which is
/// exactly what the roster promises.
class PartyLobby implements PartyLobbyChannel {
  PartyLobby(this._sb);

  final SupabaseService _sb;
  static const channelName = 'party:lobby';

  RealtimeChannel? _channel;
  bool _joined = false;

  /// Every profile in the lobby, by id.
  static final online = ValueNotifier<Map<String, PartyProfile>>(
    const <String, PartyProfile>{},
  );

  bool get joined => _joined;

  @override
  Future<void> join() async {
    await PartySocial.load();
    final me = PartySocial.me.value;
    if (me == null || _joined) return;
    _joined = true;
    final channel = _sb.client.channel(channelName);
    _channel = channel;
    channel
      ..onPresenceSync((_) => _read())
      ..onPresenceJoin((_) => _read())
      ..onPresenceLeave((_) => _read());
    final token = _sb.client.auth.currentSession?.accessToken;
    if (token != null && token.isNotEmpty) {
      unawaited(_sb.client.realtime.setAuth(token));
    }
    channel.subscribe((status, _) {
      if (status == RealtimeSubscribeStatus.subscribed) {
        channel.track(me.toJson());
      }
    });
  }

  void _read() {
    final channel = _channel;
    if (channel == null) return;
    final next = <String, PartyProfile>{};
    try {
      for (final state in channel.presenceState()) {
        for (final presence in state.presences) {
          final profile = PartyProfile.fromJson(presence.payload);
          if (profile == null) continue;
          next[profile.id] = profile;
        }
      }
    } catch (_) {
      return;
    }
    final me = PartySocial.me.value;
    if (me != null) next.remove(me.id);
    online.value = next;
    for (final profile in next.values) {
      unawaited(PartySocial.learnProfile(profile));
    }
  }

  /// Announces a renamed profile to everyone already in the lobby.
  @override
  Future<void> republish() async {
    final me = PartySocial.me.value;
    final channel = _channel;
    if (me == null || channel == null) return;
    try {
      await channel.track(me.toJson());
    } catch (_) {
      // Presence is re-sent by the next join; nothing to repair here.
    }
  }

  @override
  Future<void> leave() async {
    final channel = _channel;
    _channel = null;
    _joined = false;
    online.value = const {};
    if (channel == null) return;
    try {
      await channel.untrack();
    } catch (_) {}
    await _sb.client.removeChannel(channel);
  }
}
