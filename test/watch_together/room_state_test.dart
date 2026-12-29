// test/watch_together/room_state_test.dart
import 'package:flutter_test/flutter_test.dart';
import 'package:watch_app/features/watch_together/model/room_state.dart';

void main() {
  test('RoomState survives a map round-trip', () {
    const r = RoomState(
      code: 'ABC234', hostId: 'u1', hostName: 'Kr', hostAvatar: '',
      sourceId: 'cs:hd', sourceLabel: '4K HDHUB', showUrl: 'https://x/y',
      showTitle: 'Demo', cover: 'https://x/c.jpg', episodeId: 'S1E1',
      episodeNumber: 1, episodeUrl: 'data://1', category: 'sub',
      malId: 42, tmdbId: null, positionMs: 1000, playing: true, rate: 1.0,
      updatedAt: 99, status: 'active',
    );
    final back = RoomState.fromMap(r.toMap());
    expect(back, equals(r));
    expect(back.positionMs, 1000);
    expect(back.playing, true);
  });

  test('RoomParticipant + RoomMessage round-trip', () {
    const p = RoomParticipant(
        userId: 'u1', name: 'Kr', avatar: '', state: 'watching',
        joinedAt: 10, lastSeenAt: 20);
    expect(RoomParticipant.fromMap(p.toMap()), equals(p));
    const m = RoomMessage(userId: 'u1', name: 'Kr', avatar: '', text: 'hi', createdAt: 5);
    expect(RoomMessage.fromMap(m.toMap()), equals(m));
  });

  test('a participant keeps the room owner’s mutes and control grant', () {
    const p = RoomParticipant(
      userId: 'u2',
      name: 'Kr',
      avatar: '',
      state: 'watching',
      joinedAt: 10,
      lastSeenAt: 20,
      silenced: true,
      controls: true,
    );
    final back = RoomParticipant.fromMap(p.toMap());
    expect(back.silenced, isTrue);
    expect(back.controls, isTrue);
    expect(back, equals(p));

    // A roster entry written before those fields existed reads as neither.
    final legacy = RoomParticipant.fromMap({
      'userId': 'u3',
      'name': 'Old',
      'state': 'watching',
      'joinedAt': 1,
      'lastSeenAt': 2,
    });
    expect(legacy.silenced, isFalse);
    expect(legacy.controls, isFalse);

    final changed = p.copyWith(silenced: false);
    expect(changed.silenced, isFalse);
    expect(changed.controls, isTrue, reason: 'one flag does not clear the other');
  });

  test('RoomState.mode round-trips and defaults to lobby', () {
    final base = RoomState.fromMap({'code': 'X'}); // missing mode
    expect(base.mode, 'lobby');
    final playing = base.copyWith(mode: 'playing');
    expect(RoomState.fromMap(playing.toMap()).mode, 'playing');
  });
}
