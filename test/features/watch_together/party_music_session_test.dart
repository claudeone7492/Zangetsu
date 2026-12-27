import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:watch_app/core/music/music_track.dart';
import 'package:watch_app/features/watch_together/model/party_music.dart';
import 'package:watch_app/features/watch_together/music_room_channel.dart';
import 'package:watch_app/features/watch_together/party_music_session.dart';

/// A room wire that keeps what it was told and can push to its watchers.
class _FakeChannel implements MusicRoomChannel {
  final sent = <PartyEvent>[];
  final _incoming = StreamController<PartyEvent>.broadcast();

  @override
  Future<void> send(
    String code,
    String event,
    Map<String, dynamic> payload,
  ) async => sent.add(PartyEvent(event, payload));

  @override
  Stream<PartyEvent> watch(String code, {required List<String> events}) =>
      _incoming.stream.where((e) => events.contains(e.event));

  @override
  Future<void> leave(String code) async {}

  void hear(PartyEvent event) => _incoming.add(event);

  Future<void> settle() => Future<void>.delayed(Duration.zero);
}

class _FakePlayer extends ChangeNotifier implements MusicRoomTarget {
  _FakePlayer({this.track, this.position = Duration.zero, this.playing = false});

  MusicTrack? track;
  @override
  Duration position;
  @override
  bool playing;
  @override
  double rate = 1.0;

  final opened = <String>[];
  final seeks = <Duration>[];
  final calls = <String>[];
  bool Function(String action, Duration? at)? gateSetting;

  @override
  MusicTrack? get current => track;

  @override
  set gate(bool Function(String action, Duration? at)? gate) =>
      gateSetting = gate;

  bool get gated => gateSetting != null;

  @override
  Future<void> open(MusicTrack next, {Duration? at}) async {
    track = next;
    position = at ?? Duration.zero;
    opened.add(next.id);
    calls.add('open');
    notifyListeners();
  }

  @override
  Future<void> play() async {
    playing = true;
    calls.add('play');
  }

  @override
  Future<void> pause() async {
    playing = false;
    calls.add('pause');
  }

  @override
  Future<void> seek(Duration at) async {
    position = at;
    seeks.add(at);
    calls.add('seek');
  }

  @override
  Future<void> setRate(double value) async {
    rate = value;
    calls.add('rate');
  }
}

MusicTrack _track(String id) => MusicTrack(
  id: id,
  title: 'Song $id',
  artist: 'Artist',
  album: 'Album',
  coverUrl: 'https://img/$id.jpg',
  durationSeconds: 200,
);

PartyMusicState _beat({
  String trackId = 'a',
  int positionMs = 30000,
  bool playing = true,
  int updatedAt = 0,
}) => PartyMusicState(
  from: 'dj',
  hostName: 'DJ',
  trackId: trackId,
  title: 'Song $trackId',
  artist: 'Artist',
  album: 'Album',
  cover: 'https://img/$trackId.jpg',
  durationSeconds: 200,
  positionMs: positionMs,
  playing: playing,
  updatedAt: updatedAt,
);

void main() {
  group('a beat answers "where is the song now"', () {
    test('a playing room moves with the wall clock', () {
      final now = DateTime.fromMillisecondsSinceEpoch(10000);
      final state = _beat(positionMs: 5000, updatedAt: 8000);
      expect(state.positionAt(now), const Duration(seconds: 7));
    });

    test('a paused room does not move', () {
      final now = DateTime.fromMillisecondsSinceEpoch(10000);
      final state = _beat(positionMs: 5000, playing: false, updatedAt: 1000);
      expect(state.positionAt(now), const Duration(seconds: 5));
    });

    test('drift is a distance, never a direction', () {
      final now = DateTime.fromMillisecondsSinceEpoch(10000);
      final state = _beat(positionMs: 9000, updatedAt: 10000);
      expect(state.driftFrom(const Duration(seconds: 4), now), const Duration(seconds: 5));
      expect(state.driftFrom(const Duration(seconds: 12), now), const Duration(seconds: 3));
    });

    test('the wire round-trips', () {
      final state = _beat();
      expect(PartyMusicState.fromMap(state.toMap()), state);
    });

    test('a beat becomes a playable track', () {
      final track = _beat(trackId: 'z').toTrack();
      expect(track.id, 'z');
      expect(track.coverUrl, 'https://img/z.jpg');
    });
  });

  group('the host', () {
    test('publishes its song as soon as the room opens', () async {
      final channel = _FakeChannel();
      final player = _FakePlayer(track: _track('a'), position: const Duration(seconds: 12));
      final session = PartyMusicSession(
        code: 'ROOM',
        isHost: true,
        selfId: 'dj',
        selfName: 'DJ',
        channel: channel,
        target: player,
      );
      addTearDown(session.stop);

      await session.start();

      expect(channel.sent.single.event, PartyMusicSession.eventState);
      expect(channel.sent.single.payload['trackId'], 'a');
      expect(channel.sent.single.payload['positionMs'], 12000);
      expect(player.gated, isFalse, reason: 'the DJ keeps its own controls');
    });

    test('answers a guest that joins late', () async {
      final channel = _FakeChannel();
      final player = _FakePlayer(track: _track('a'));
      final session = PartyMusicSession(
        code: 'ROOM',
        isHost: true,
        selfId: 'dj',
        selfName: 'DJ',
        channel: channel,
        target: player,
      );
      addTearDown(session.stop);
      await session.start();
      channel.sent.clear();

      channel.hear(const PartyEvent(PartyMusicSession.eventAsk, {'from': 'guest'}));
      await channel.settle();

      expect(channel.sent.single.event, PartyMusicSession.eventState);
      expect(channel.sent.single.payload['trackId'], 'a');
    });

    test('says nothing when nothing changed', () async {
      final channel = _FakeChannel();
      final player = _FakePlayer(track: _track('a'));
      final session = PartyMusicSession(
        code: 'ROOM',
        isHost: true,
        selfId: 'dj',
        selfName: 'DJ',
        channel: channel,
        target: player,
      );
      addTearDown(session.stop);
      await session.start();
      channel.sent.clear();

      player.notifyListeners();
      await Future<void>.delayed(const Duration(milliseconds: 450));

      expect(channel.sent, isEmpty);
    });
  });

  group('the guest', () {
    test('asks for the song, and refuses its own transport', () async {
      final channel = _FakeChannel();
      final player = _FakePlayer();
      final session = PartyMusicSession(
        code: 'ROOM',
        isHost: false,
        selfId: 'guest',
        selfName: 'Guest',
        channel: channel,
        target: player,
      );
      addTearDown(session.stop);

      await session.start();

      expect(channel.sent.single.event, PartyMusicSession.eventAsk);
      expect(player.gateSetting?.call('toggle', null), isTrue);
    });

    test('opens the host song at the host second', () async {
      final channel = _FakeChannel();
      final player = _FakePlayer();
      final session = PartyMusicSession(
        code: 'ROOM',
        isHost: false,
        selfId: 'guest',
        selfName: 'Guest',
        channel: channel,
        target: player,
      );
      addTearDown(session.stop);
      await session.start();

      final now = DateTime.now().millisecondsSinceEpoch;
      channel.hear(
        PartyEvent(
          PartyMusicSession.eventState,
          _beat(positionMs: 42000, updatedAt: now).toMap(),
        ),
      );
      await channel.settle();

      expect(player.opened, ['a']);
      expect(player.track?.title, 'Song a');
      expect(player.position.inMilliseconds, closeTo(42000, 200));
      expect(player.playing, isTrue);
      expect(session.following, isTrue);
    });

    test('leaves a small drift alone and corrects a large one', () async {
      final channel = _FakeChannel();
      final player = _FakePlayer(track: _track('a'), position: const Duration(seconds: 30));
      final session = PartyMusicSession(
        code: 'ROOM',
        isHost: false,
        selfId: 'guest',
        selfName: 'Guest',
        channel: channel,
        target: player,
      );
      addTearDown(session.stop);
      await session.start();

      var now = DateTime.now().millisecondsSinceEpoch;
      channel.hear(
        PartyEvent(
          PartyMusicSession.eventState,
          _beat(positionMs: 30900, updatedAt: now).toMap(),
        ),
      );
      await channel.settle();
      expect(player.seeks, isEmpty, reason: '900ms is not worth a skip');

      now = DateTime.now().millisecondsSinceEpoch;
      channel.hear(
        PartyEvent(
          PartyMusicSession.eventState,
          _beat(positionMs: 60000, updatedAt: now).toMap(),
        ),
      );
      await channel.settle();
      expect(player.seeks.single.inMilliseconds, closeTo(60000, 200));
    });

    test('mirrors a pause, once', () async {
      final channel = _FakeChannel();
      final player = _FakePlayer(track: _track('a'), position: const Duration(seconds: 30), playing: true);
      final session = PartyMusicSession(
        code: 'ROOM',
        isHost: false,
        selfId: 'guest',
        selfName: 'Guest',
        channel: channel,
        target: player,
      );
      addTearDown(session.stop);
      await session.start();

      final map = _beat(positionMs: 30000, playing: false).toMap();
      channel.hear(PartyEvent(PartyMusicSession.eventState, map));
      await channel.settle();
      channel.hear(PartyEvent(PartyMusicSession.eventState, map));
      await channel.settle();

      expect(player.calls.where((c) => c == 'pause').length, 1);
      expect(player.playing, isFalse);
    });

    test('ignores its own echo', () async {
      final channel = _FakeChannel();
      final player = _FakePlayer(track: _track('a'));
      final session = PartyMusicSession(
        code: 'ROOM',
        isHost: false,
        selfId: 'guest',
        selfName: 'Guest',
        channel: channel,
        target: player,
      );
      addTearDown(session.stop);
      await session.start();
      player.calls.clear();

      channel.hear(
        PartyEvent(PartyMusicSession.eventState, {
          ..._beat(trackId: 'b').toMap(),
          'from': 'guest',
        }),
      );
      await channel.settle();

      expect(player.opened, isEmpty);
    });

    test('a host ignores a guest beat', () async {
      final channel = _FakeChannel();
      final player = _FakePlayer(track: _track('a'));
      final session = PartyMusicSession(
        code: 'ROOM',
        isHost: true,
        selfId: 'dj',
        selfName: 'DJ',
        channel: channel,
        target: player,
      );
      addTearDown(session.stop);
      await session.start();
      player.calls.clear();

      channel.hear(PartyEvent(PartyMusicSession.eventState, _beat(trackId: 'b').toMap()));
      await channel.settle();

      expect(player.opened, isEmpty);
      expect(player.track?.id, 'a');
    });
  });

  test('stopping gives the transport back and forgets the room', () async {
    final channel = _FakeChannel();
    final player = _FakePlayer(track: _track('a'));
    final session = PartyMusicSession(
      code: 'ROOM',
      isHost: false,
      selfId: 'guest',
      selfName: 'Guest',
      channel: channel,
      target: player,
    );
    await session.start();
    expect(player.gated, isTrue);

    await session.stop();

    expect(player.gated, isFalse);
    expect(session.room, isNull);
  });
}
