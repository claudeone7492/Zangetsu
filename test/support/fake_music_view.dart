import 'package:flutter/foundation.dart';
import 'package:watch_app/core/music/music_player.dart';
import 'package:watch_app/core/music/music_track.dart';
import 'package:watch_app/features/music/music_now_playing_view.dart';

/// Stands in for the media engine, which cannot build native libraries here.
class FakeMusicView extends ChangeNotifier implements MusicNowPlayingView {
  FakeMusicView({this.queue = const [], this.at = -1});

  @override
  final List<MusicTrack> queue;
  int at;

  @override
  MusicTrack? get current => at >= 0 && at < queue.length ? queue[at] : null;

  @override
  bool playing = false;

  @override
  bool buffering = false;

  @override
  List<MusicTrack> get upNext => at < 0 ? const [] : queue.sublist(at + 1);

  @override
  final ValueNotifier<Duration> position = ValueNotifier(Duration.zero);

  @override
  final ValueNotifier<Duration> duration = ValueNotifier(
    const Duration(seconds: 200),
  );

  @override
  bool shuffle = false;

  @override
  LoopMode repeat = LoopMode.off;

  @override
  double volume = 100;

  @override
  int get index => at;

  final jumped = <int>[];
  final removed = <int>[];
  final volumes = <double>[];

  @override
  Future<void> toggle() async {
    playing = !playing;
    notifyListeners();
  }

  @override
  Future<void> next() async {}

  @override
  Future<void> previous() async {}

  @override
  Future<void> seek(Duration at) async {}

  @override
  Future<void> jumpTo(int index) async => jumped.add(index);

  @override
  Future<LyricsData> lyricsFor(MusicTrack track) async => LyricsData.empty();

  @override
  void toggleShuffle() => shuffle = !shuffle;

  @override
  void cycleRepeat() =>
      repeat = LoopMode.values[(repeat.index + 1) % LoopMode.values.length];

  @override
  Future<void> setVolume(double v) async {
    volume = v;
    volumes.add(v);
  }

  @override
  void removeAt(int index) => removed.add(index);

  @override
  void reorder(int from, int to) {}
}
