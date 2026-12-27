import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../core/music/music_player.dart';
import '../../core/music/music_track.dart';
import 'model/party_music.dart';
import 'music_room_channel.dart';

/// What a listening room can drive.
///
/// The session below only needs a song, a position and four verbs, so it takes
/// this rather than the app's player — a widget test can follow a room without
/// a sound card or a network.
abstract class MusicRoomTarget {
  MusicTrack? get current;
  Duration get position;
  bool get playing;
  double get rate;

  void addListener(VoidCallback listener);
  void removeListener(VoidCallback listener);

  Future<void> open(MusicTrack track, {Duration? at});
  Future<void> play();
  Future<void> pause();
  Future<void> seek(Duration at);
  Future<void> setRate(double rate);

  /// While a guest is in a room, its own transport controls are refused: the
  /// DJ's beat already says where the song is, and a guest that seeks would be
  /// dragged back a second later.
  set gate(bool Function(String action, Duration? at)? gate);
}

/// The app's single music player, wearing [MusicRoomTarget].
class PlayerMusicRoomTarget implements MusicRoomTarget {
  PlayerMusicRoomTarget([MusicPlayer? player])
    : _player = player ?? MusicPlayer.instance;

  final MusicPlayer _player;
  double _rate = 1.0;

  @override
  MusicTrack? get current => _player.current;

  @override
  Duration get position => _player.position.value;

  @override
  bool get playing => _player.playing;

  @override
  double get rate => _rate;

  @override
  void addListener(VoidCallback listener) => _player.addListener(listener);

  @override
  void removeListener(VoidCallback listener) =>
      _player.removeListener(listener);

  @override
  Future<void> open(MusicTrack track, {Duration? at}) async {
    if (_player.current?.id == track.id) {
      if (at != null) await _player.partySeek(at);
      if (!_player.playing) await _player.partyPlay();
      return;
    }
    await _player.partyOpen(track);
    if (at != null) await _player.partySeek(at);
  }

  @override
  Future<void> play() => _player.partyPlay();

  @override
  Future<void> pause() => _player.partyPause();

  @override
  Future<void> seek(Duration at) => _player.partySeek(at);

  @override
  Future<void> setRate(double rate) async {
    _rate = rate;
    await _player.partyRate(rate);
  }

  @override
  set gate(bool Function(String action, Duration? at)? gate) =>
      _player.partyGate = gate;
}

/// Listening together: one device plays, everyone else follows its beat.
///
/// The host publishes the track, the position and whether it is playing — on
/// every change and again on a slow beat, because a broadcast can be dropped
/// and a room that has drifted should pull itself back without a manual click.
/// Guests apply the beat only when it means something: a different song is
/// opened, the same song is sought only past [driftTolerance], and a pause or a
/// play is mirrored once.
///
/// Nothing here is stored, so a room is over the moment its DJ stops.
class PartyMusicSession extends ChangeNotifier {
  PartyMusicSession({
    required this.code,
    required this.isHost,
    required this.selfId,
    required this.selfName,
    required MusicRoomChannel channel,
    required MusicRoomTarget target,
    this.beat = const Duration(seconds: 4),
    this.driftTolerance = const Duration(milliseconds: 1200),
  }) : _channel = channel,
       _target = target,
       _rate = target.rate;

  static const String eventState = 'music_state';
  static const String eventAsk = 'music_ask';

  final String code;
  final bool isHost;
  final String selfId;
  final String selfName;
  final Duration beat;

  /// Beyond this the guest seeks; below it, seeking would be heard as a skip.
  final Duration driftTolerance;

  final MusicRoomChannel _channel;
  final MusicRoomTarget _target;

  PartyMusicState? _room;
  PartyMusicState? _lastSent;
  StreamSubscription<PartyEvent>? _wire;
  Timer? _beat;
  Timer? _settle;
  bool _started = false;
  bool _applying = false;
  double _rate;

  /// The room as it was last heard (a guest) or last described (a host).
  PartyMusicState? get room => _room;

  /// True while this device is the one playing for everyone.
  bool get isDj => isHost;

  /// A guest with a song to follow.
  bool get following => !isHost && _room != null;

  Future<void> start() async {
    if (_started) return;
    _started = true;
    _wire = _channel
        .watch(code, events: [eventState, eventAsk])
        .listen(_onEvent);
    if (isHost) {
      _target.addListener(_publishSoon);
      await _publish();
      _beat = Timer.periodic(beat, (_) => _publish());
    } else {
      // A guest that joins mid-song has heard nothing yet, so it asks once.
      _target.gate = (action, at) => true;
      await _channel.send(code, eventAsk, {'from': selfId});
    }
    notifyListeners();
  }

  Future<void> stop() async {
    if (!_started) return;
    _started = false;
    _beat?.cancel();
    _beat = null;
    _settle?.cancel();
    _settle = null;
    // Cancellation is not something to wait on: the subscription stops taking
    // messages the moment it is asked, and awaiting it can outlive the screen
    // that closed the room.
    unawaited(_wire?.cancel() ?? Future<void>.value());
    _wire = null;
    _target.removeListener(_publishSoon);
    _target.gate = null;
    _room = null;
    await _channel.leave(code);
    notifyListeners();
  }

  void _onEvent(PartyEvent event) {
    if (event.payload['from'] == selfId) return;
    switch (event.event) {
      case eventAsk:
        if (isHost) unawaited(_publish(force: true));
      case eventState:
        if (isHost) return;
        unawaited(_follow(PartyMusicState.fromMap(event.payload)));
    }
  }

  /// Coalesces the player's bursts of notifications into one message: a seek
  /// fires several, and a room needs the one where the song ended up.
  void _publishSoon() {
    _settle?.cancel();
    _settle = Timer(const Duration(milliseconds: 350), _publish);
  }

  Future<void> _publish({bool force = false}) async {
    final track = _target.current;
    if (track == null) return;
    final state = PartyMusicState(
      from: selfId,
      hostName: selfName,
      trackId: track.id,
      title: track.title,
      artist: track.artist,
      album: track.album,
      cover: track.coverUrl,
      durationSeconds: track.durationSeconds,
      positionMs: _target.position.inMilliseconds,
      playing: _target.playing,
      rate: _rate,
      updatedAt: DateTime.now().millisecondsSinceEpoch,
    );
    final last = _lastSent;
    // Nothing worth a message: same song, same transport, and the position has
    // not moved enough to matter. A playing host still clears this on the next
    // beat, which is what keeps a drifting guest honest.
    if (!force &&
        last != null &&
        last.trackId == state.trackId &&
        last.playing == state.playing &&
        last.rate == state.rate &&
        (last.positionMs - state.positionMs).abs() < 2000) {
      return;
    }
    _lastSent = state;
    _room = state;
    notifyListeners();
    await _channel.send(code, eventState, state.toMap());
  }

  Future<void> _follow(PartyMusicState state) async {
    if (_applying) return;
    _applying = true;
    _room = state;
    notifyListeners();
    try {
      final now = DateTime.now();
      final at = state.positionAt(now);
      if (_target.current?.id != state.trackId) {
        await _target.open(state.toTrack(), at: at);
      } else if (state.driftFrom(_target.position, now) > driftTolerance) {
        await _target.seek(at);
      }
      if (state.rate > 0 && (state.rate - _target.rate).abs() > 0.01) {
        _rate = state.rate;
        await _target.setRate(state.rate);
      }
      if (state.playing && !_target.playing) {
        await _target.play();
      } else if (!state.playing && _target.playing) {
        await _target.pause();
      }
    } finally {
      _applying = false;
    }
  }
}
