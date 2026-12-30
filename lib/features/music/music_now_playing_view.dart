import 'package:flutter/foundation.dart';

import '../../core/music/music_player.dart';
import '../../core/music/music_track.dart';

/// What the now-playing screen needs, and nothing else.
///
/// `MusicPlayer.instance` builds a media_kit player in its constructor, which
/// needs native libraries a widget test does not have. Everything below is a
/// thin answer over that singleton; the seam exists so the screen's layout and
/// states can be tested without a sound card, not so the engine can be replaced.
abstract class MusicNowPlayingView implements Listenable {
  MusicTrack? get current;
  bool get playing;
  bool get buffering;
  List<MusicTrack> get upNext;
  ValueListenable<Duration> get position;
  ValueListenable<Duration> get duration;

  Future<void> toggle();
  Future<void> next();
  Future<void> previous();
  Future<void> seek(Duration at);
  Future<void> jumpTo(int index);
  Future<LyricsData> lyricsFor(MusicTrack track);

  // The parts of the player VyseTV puts on its own page: the shuffle and
  // repeat switches, the volume, and the queue edits.
  bool get shuffle;
  LoopMode get repeat;
  double get volume;
  List<MusicTrack> get queue;
  int get index;

  void toggleShuffle();
  void cycleRepeat();
  Future<void> setVolume(double v);
  void removeAt(int index);
  void reorder(int from, int to);
}

/// The real one: every call lands on the app's single music player.
class PlayerMusicView extends ChangeNotifier implements MusicNowPlayingView {
  PlayerMusicView([MusicPlayer? player])
    : _player = player ?? MusicPlayer.instance {
    _player.addListener(notifyListeners);
  }

  final MusicPlayer _player;

  @override
  MusicTrack? get current => _player.current;

  @override
  bool get playing => _player.playing;

  @override
  bool get buffering => _player.buffering;

  @override
  List<MusicTrack> get upNext => _player.upNext;

  @override
  ValueListenable<Duration> get position => _player.position;

  @override
  ValueListenable<Duration> get duration => _player.duration;

  @override
  Future<void> toggle() => _player.toggle();

  @override
  Future<void> next() => _player.next();

  @override
  Future<void> previous() => _player.previous();

  @override
  Future<void> seek(Duration at) => _player.seek(at);

  @override
  Future<void> jumpTo(int index) => _player.jumpTo(index);

  @override
  Future<LyricsData> lyricsFor(MusicTrack track) => _player.lyricsFor(track);

  @override
  bool get shuffle => _player.shuffle;

  @override
  LoopMode get repeat => _player.repeat;

  @override
  double get volume => _player.volume;

  @override
  List<MusicTrack> get queue => _player.queue;

  @override
  int get index => _player.index;

  @override
  void toggleShuffle() {
    _player.toggleShuffle();
    notifyListeners();
  }

  @override
  void cycleRepeat() {
    _player.cycleRepeat();
    notifyListeners();
  }

  @override
  Future<void> setVolume(double v) => _player.setVolume(v);

  @override
  void removeAt(int index) {
    _player.removeAt(index);
    notifyListeners();
  }

  @override
  void reorder(int from, int to) {
    _player.reorder(from, to);
    notifyListeners();
  }

  @override
  void dispose() {
    _player.removeListener(notifyListeners);
    super.dispose();
  }
}
