import 'package:flutter/foundation.dart';
import 'package:watch_app/core/audiobooks/audiobook_model.dart';
import 'package:watch_app/core/audiobooks/audiobook_player.dart';

/// A player with no engine behind it: the screens are what is under test, and
/// media_kit needs a native library a widget test cannot load.
class FakeAudiobookPlayer extends ChangeNotifier implements AudiobookPlayerView {
  FakeAudiobookPlayer({List<BookProgress>? recents})
    : _recents = ValueNotifier<List<BookProgress>>(recents ?? const []);

  final ValueNotifier<List<BookProgress>> _recents;

  @override
  Audiobook? book;
  @override
  List<AudiobookChapter> chapters = const [];
  @override
  int chapter = 0;
  @override
  bool playing = false;
  @override
  bool buffering = false;
  @override
  bool loading = false;
  @override
  String? error;
  @override
  double speed = 1;
  @override
  DateTime? sleepAt;
  @override
  bool sleepAtChapterEnd = false;

  @override
  final ValueNotifier<Duration> position = ValueNotifier(Duration.zero);
  @override
  final ValueNotifier<Duration> duration = ValueNotifier(Duration.zero);
  @override
  ValueListenable<List<BookProgress>> get recents => _recents;

  /// Every call the screens made, in order — what a test asserts against.
  final calls = <String>[];

  @override
  AudiobookChapter? get currentChapter =>
      chapter >= 0 && chapter < chapters.length ? chapters[chapter] : null;
  @override
  bool get hasNext => chapter < chapters.length - 1;
  @override
  bool get hasPrev => chapter > 0;
  @override
  bool get sleeping => sleepAt != null || sleepAtChapterEnd;

  @override
  bool isLoaded(Audiobook b) => book?.uuid == b.uuid;

  @override
  BookProgress? progressFor(Audiobook b) {
    for (final r in _recents.value) {
      if (r.book.uuid == b.uuid) return r;
    }
    return null;
  }

  @override
  Future<void> play(
    Audiobook b,
    List<AudiobookChapter> chaps, {
    int? chapterIndex,
    Duration? at,
  }) async {
    book = b;
    chapters = chaps;
    chapter = chapterIndex ?? progressFor(b)?.chapter ?? 0;
    position.value = at ?? Duration.zero;
    playing = true;
    calls.add('play:${b.uuid}:${chaps.length}:$chapter');
    notifyListeners();
  }

  @override
  Future<void> toggle() async {
    playing = !playing;
    calls.add('toggle:$playing');
    notifyListeners();
  }

  @override
  Future<void> pause() async {
    playing = false;
    calls.add('pause');
    notifyListeners();
  }

  @override
  Future<void> seek(Duration p) async {
    position.value = p;
    calls.add('seek:${p.inSeconds}');
    notifyListeners();
  }

  @override
  Future<void> skipBy(Duration delta) => seek(position.value + delta);

  @override
  Future<void> jumpToChapter(int index) async {
    chapter = index;
    calls.add('chapter:$index');
    notifyListeners();
  }

  @override
  Future<void> nextChapter() => jumpToChapter(chapter + 1);

  @override
  Future<void> previousChapter() async {
    if (position.value > const Duration(seconds: 5) || !hasPrev) {
      await seek(Duration.zero);
    } else {
      await jumpToChapter(chapter - 1);
    }
  }

  @override
  Future<void> setSpeed(double value) async {
    speed = value;
    calls.add('speed:$value');
    notifyListeners();
  }

  @override
  void setSleepTimer(Duration? after) {
    sleepAt = after == null ? null : DateTime.now().add(after);
    sleepAtChapterEnd = false;
    calls.add('sleep:${after?.inMinutes ?? 0}');
    notifyListeners();
  }

  @override
  void sleepAtEndOfChapter() {
    sleepAt = null;
    sleepAtChapterEnd = true;
    calls.add('sleep:chapter');
    notifyListeners();
  }

  @override
  void clearSleepTimer() => setSleepTimer(null);

  @override
  Future<void> forget(Audiobook b) async {
    _recents.value = [
      for (final r in _recents.value)
        if (r.book.uuid != b.uuid) r,
    ];
    calls.add('forget:${b.uuid}');
    notifyListeners();
  }
}
