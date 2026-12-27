import 'dart:math';

import 'package:flutter/foundation.dart';

import '../../core/di/injector.dart';
import '../../core/music/music_track.dart';
import '../../core/pair/pair_protocol.dart';
import '../watch_together/music_room_channel.dart';
import '../watch_together/party_music_session.dart';
import '../watch_together/watch_room_service.dart';

/// The app's one listening room, if it is in one.
///
/// Held here rather than in the sheet so the session outlives the screen that
/// opened it: the sheet can be dismissed, the room is still playing.
class MusicParty extends ChangeNotifier {
  MusicParty({MusicRoomChannel? channel, MusicRoomTarget? target})
    : _channel = channel,
      _targetOverride = target;

  static final MusicParty instance = MusicParty();

  final MusicRoomChannel? _channel;
  final MusicRoomTarget? _targetOverride;

  // Built on first use: the app's player opens native libraries, and a screen
  // that merely draws the room button must not pay for that.
  MusicRoomTarget? _lazyTarget;

  MusicRoomTarget get _target =>
      _targetOverride ?? (_lazyTarget ??= PlayerMusicRoomTarget());

  PartyMusicSession? _session;
  String? _error;

  PartyMusicSession? get session => _session;

  bool get active => _session != null;

  /// Why the last start or join failed, in words for the sheet.
  String? get error => _error;

  MusicRoomChannel get _wire =>
      _channel ?? RealtimeMusicRoomChannel(sl<WatchRoomService>());

  static String _newId() =>
      '${DateTime.now().microsecondsSinceEpoch}-${Random().nextInt(1 << 30)}';

  /// Opens a room around what this device is playing.
  Future<bool> host() async {
    final track = _target.current;
    if (track == null) {
      _error = 'Play something first.';
      notifyListeners();
      return false;
    }
    await leave();
    _error = null;
    final code = generatePairCode();
    final session = PartyMusicSession(
      code: code,
      isHost: true,
      selfId: _newId(),
      selfName: 'DJ',
      channel: _wire,
      target: _target,
    );
    _session = session;
    session.addListener(notifyListeners);
    await session.start();
    notifyListeners();
    return true;
  }

  /// Follows the room with [code].
  Future<bool> join(String code) async {
    final digits = code.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.length != kPairCodeLength) {
      _error = 'A room code is $kPairCodeLength digits.';
      notifyListeners();
      return false;
    }
    await leave();
    _error = null;
    final session = PartyMusicSession(
      code: digits,
      isHost: false,
      selfId: _newId(),
      selfName: 'Guest',
      channel: _wire,
      target: _target,
    );
    _session = session;
    session.addListener(notifyListeners);
    await session.start();
    notifyListeners();
    return true;
  }

  /// Leaves the room. The music keeps playing for this device, unlinked.
  Future<void> leave() async {
    final session = _session;
    _session = null;
    session?.removeListener(notifyListeners);
    await session?.stop();
    notifyListeners();
  }

  /// The song the room is on, for a label.
  MusicTrack? get roomTrack => _session?.room?.toTrack();
}
