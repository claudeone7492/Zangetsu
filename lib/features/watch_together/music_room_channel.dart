import 'dart:async';

import 'package:equatable/equatable.dart';

import 'watch_room_service.dart';

/// One message on a room's channel.
class PartyEvent extends Equatable {
  const PartyEvent(this.event, this.payload);

  final String event;
  final Map<String, dynamic> payload;

  @override
  List<Object?> get props => [event, payload];
}

/// The wire a listening room runs on.
///
/// A listening room needs no database: the song, its position and the chat all
/// travel as broadcast on the room's channel, and nothing is stored. That is
/// also why a room ends when the DJ leaves — there is nothing to rejoin.
abstract class MusicRoomChannel {
  Future<void> send(String code, String event, Map<String, dynamic> payload);

  /// Every message named in [events] on room [code], for as long as the
  /// subscription is held.
  Stream<PartyEvent> watch(String code, {required List<String> events});

  Future<void> leave(String code);
}

/// The real one: the shared `party:<code>` channel the watch-together rooms
/// already use, so a music room and a video room can share a code space without
/// two sockets or a second service.
class RealtimeMusicRoomChannel implements MusicRoomChannel {
  RealtimeMusicRoomChannel(this._rooms);

  final WatchRoomService _rooms;

  @override
  Future<void> send(String code, String event, Map<String, dynamic> payload) =>
      _rooms.sendPartyEvent(code, event, payload);

  @override
  Stream<PartyEvent> watch(String code, {required List<String> events}) =>
      _rooms
          .watchPartyEvents(code, events: events)
          .map((m) => PartyEvent(m.$1, m.$2));

  @override
  Future<void> leave(String code) async => _rooms.closeChannel(code);
}
