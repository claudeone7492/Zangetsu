import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../playback/audio_engine.dart' as engine;
import '../playback/audio_focus.dart';
import 'audiobook_model.dart';

/// Where a listener left off in a book.
class BookProgress {
  const BookProgress({
    required this.book,
    required this.chapter,
    required this.position,
    this.chapterTitle,
    required this.at,
  });

  final Audiobook book;
  final int chapter;
  final Duration position;
  final String? chapterTitle;

  /// When this mark was written: the recents list is ordered by it.
  final DateTime at;

  Map<String, dynamic> toJson() => {
    'book': book.toJson(),
    'chapter': chapter,
    'position': position.inMilliseconds,
    'chapterTitle': chapterTitle,
    'at': at.millisecondsSinceEpoch,
  };

  static BookProgress? fromJson(Map<String, dynamic> json) {
    final book = json['book'];
    if (book is! Map) return null;
    final parsed = Audiobook.fromJson(Map<String, dynamic>.from(book));
    if (parsed.uuid.isEmpty) return null;
    return BookProgress(
      book: parsed,
      chapter: (json['chapter'] as num?)?.toInt() ?? 0,
      position: Duration(milliseconds: (json['position'] as num?)?.toInt() ?? 0),
      chapterTitle: json['chapterTitle'] as String?,
      at: DateTime.fromMillisecondsSinceEpoch(
        (json['at'] as num?)?.toInt() ?? 0,
      ),
    );
  }
}

/// What the audiobook screens draw. [AudiobookPlayer] is the one in the app;
/// a test hands its own in, because the engine needs a native library that a
/// widget test has no way to load.
abstract class AudiobookPlayerView implements Listenable {
  Audiobook? get book;
  List<AudiobookChapter> get chapters;
  int get chapter;
  bool get playing;
  bool get buffering;
  bool get loading;
  String? get error;
  double get speed;
  DateTime? get sleepAt;
  bool get sleepAtChapterEnd;
  bool get sleeping;

  ValueListenable<Duration> get position;
  ValueListenable<Duration> get duration;
  ValueListenable<List<BookProgress>> get recents;

  AudiobookChapter? get currentChapter;
  bool get hasNext;
  bool get hasPrev;

  BookProgress? progressFor(Audiobook book);
  bool isLoaded(Audiobook book);

  Future<void> play(
    Audiobook book,
    List<AudiobookChapter> chapters, {
    int? chapterIndex,
    Duration? at,
  });
  Future<void> toggle();
  Future<void> pause();
  Future<void> seek(Duration position);
  Future<void> skipBy(Duration delta);
  Future<void> jumpToChapter(int index);
  Future<void> nextChapter();
  Future<void> previousChapter();
  Future<void> setSpeed(double speed);
  void setSleepTimer(Duration? after);
  void sleepAtEndOfChapter();
  void clearSleepTimer();
  Future<void> forget(Audiobook book);
}

/// Plays one book at a time and remembers the place in every book.
///
/// Chapters are handed to it already resolved (a downloaded chapter carries the
/// path on this device instead of its address), so the player never has to ask
/// the download store anything.
class AudiobookPlayer extends ChangeNotifier implements AudiobookPlayerView {
  AudiobookPlayer({engine.Player? player}) : _player = player {
    _created = this;
    if (player != null) _bind(player);
    unawaited(_restore());
  }

  static AudiobookPlayer? _created;

  /// The app's player. Built on first use so a test that never opens a book
  /// never asks media_kit for a decoder.
  static AudiobookPlayer get instance => _created ??= AudiobookPlayer();

  static const _recentsKey = 'audiobooks.recents';
  static const _speedKey = 'audiobooks.speed';

  static const List<double> speeds = [0.75, 1, 1.25, 1.5, 1.75, 2];

  engine.Player? _player;

  /// media_kit wants its native libraries initialized, which a widget test
  /// never does: the decoder is only created once a chapter is opened.
  engine.Player get _engine => _player ??= _bind(engine.Player.audio());

  engine.Player _bind(engine.Player player) {
    player.streams.playing.listen((v) {
      playing = v;
      notifyListeners();
    });
    player.streams.buffering.listen((v) {
      buffering = v;
      notifyListeners();
    });
    player.streams.position.listen((p) {
      position.value = p;
      if ((p - _lastSaved).abs() > const Duration(seconds: 10)) _save();
    });
    player.streams.duration.listen((d) => duration.value = d);
    player.streams.completed.listen((done) {
      if (done && !loading) _onChapterEnd();
    });
    player.streams.error.listen((e) {
      error = e.message;
      notifyListeners();
    });
    return player;
  }
  @override
  final ValueNotifier<Duration> position = ValueNotifier(Duration.zero);

  @override
  final ValueNotifier<Duration> duration = ValueNotifier(Duration.zero);

  @override
  final ValueNotifier<List<BookProgress>> recents =
      ValueNotifier<List<BookProgress>>(const []);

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
  double speed = 1;
  @override
  String? error;
  @override
  DateTime? sleepAt;
  @override
  bool sleepAtChapterEnd = false;

  Timer? _sleepTimer;
  Duration _lastSaved = Duration.zero;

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
    for (final r in recents.value) {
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
    if (chaps.isEmpty) return;
    final saved = progressFor(b);
    book = b;
    chapters = chaps;
    chapter = (chapterIndex ?? saved?.chapter ?? 0).clamp(0, chaps.length - 1);
    final start = at ??
        (chapterIndex == null || chapterIndex == saved?.chapter
            ? saved?.position
            : null);
    await _open(start: start);
  }

  @override
  Future<void> jumpToChapter(int index) async {
    if (index < 0 || index >= chapters.length) return;
    chapter = index;
    await _open();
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
  Future<void> toggle() async {
    if (book == null) return;
    if (!playing) AudioFocus.claim(this, pause);
    await _engine.playOrPause();
    _save();
  }

  @override
  Future<void> pause() async {
    if (!playing) return;
    await _engine.pause();
    _save();
  }

  @override
  Future<void> seek(Duration p) async {
    await _engine.seek(p);
    position.value = p;
  }

  @override
  Future<void> skipBy(Duration delta) {
    final target = position.value + delta;
    return seek(target < Duration.zero ? Duration.zero : target);
  }

  @override
  Future<void> setSpeed(double value) async {
    speed = value;
    await _engine.setRate(value);
    notifyListeners();
    unawaited(_rememberSpeed());
  }

  /// Next speed in the ring, so one button walks 1× → 1.25× → … → 0.75× → 1×.
  Future<void> cycleSpeed() {
    final i = speeds.indexOf(speed);
    return setSpeed(speeds[(i + 1) % speeds.length]);
  }

  @override
  void setSleepTimer(Duration? after) {
    _sleepTimer?.cancel();
    sleepAtChapterEnd = false;
    if (after == null) {
      sleepAt = null;
    } else {
      sleepAt = DateTime.now().add(after);
      _sleepTimer = Timer(after, () {
        sleepAt = null;
        notifyListeners();
        unawaited(pause());
      });
    }
    notifyListeners();
  }

  @override
  void sleepAtEndOfChapter() {
    _sleepTimer?.cancel();
    _sleepTimer = null;
    sleepAt = null;
    sleepAtChapterEnd = true;
    notifyListeners();
  }

  @override
  void clearSleepTimer() => setSleepTimer(null);

  @override
  Future<void> forget(Audiobook b) async {
    final rest = [
      for (final r in recents.value)
        if (r.book.uuid != b.uuid) r,
    ];
    recents.value = rest;
    if (book?.uuid == b.uuid) {
      book = null;
      chapters = const [];
      await _engine.stop();
      notifyListeners();
    }
    unawaited(_persistRecents());
  }

  Future<void> _open({Duration? start}) async {
    final c = currentChapter;
    if (c == null) return;
    loading = true;
    error = null;
    notifyListeners();
    AudioFocus.claim(this, pause);
    await _engine.open(engine.Media(c.url, headers: c.httpHeaders, start: start));
    await _engine.setRate(speed);
    duration.value = Duration.zero;
    position.value = start ?? Duration.zero;
    loading = false;
    notifyListeners();
    _save();
  }

  void _onChapterEnd() {
    if (sleepAtChapterEnd) {
      sleepAtChapterEnd = false;
      notifyListeners();
      unawaited(pause());
      return;
    }
    if (hasNext) {
      unawaited(nextChapter());
    } else {
      unawaited(pause());
    }
  }

  void _save() {
    final b = book;
    if (b == null) return;
    _lastSaved = position.value;
    final mark = BookProgress(
      book: b,
      chapter: chapter,
      position: position.value,
      chapterTitle: currentChapter?.title,
      at: DateTime.now(),
    );
    recents.value = [
      mark,
      for (final r in recents.value)
        if (r.book.uuid != b.uuid) r,
    ];
    unawaited(_persistRecents());
  }

  Future<void> _persistRecents() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _recentsKey,
        jsonEncode([for (final r in recents.value) r.toJson()]),
      );
    } catch (_) {
      // No preferences plugin (tests, headless): the list stays in memory.
    }
  }

  Future<void> _rememberSpeed() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setDouble(_speedKey, speed);
    } catch (_) {}
  }

  Future<void> _restore() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final speed = prefs.getDouble(_speedKey);
      if (speed != null && speed > 0) {
        this.speed = speed;
        notifyListeners();
      }
      final raw = prefs.getString(_recentsKey);
      if (raw == null || raw.isEmpty) return;
      final decoded = jsonDecode(raw);
      if (decoded is! List) return;
      final marks = <BookProgress>[
        for (final item in decoded)
          if (item is Map)
            ?BookProgress.fromJson(Map<String, dynamic>.from(item)),
      ]..sort((a, b) => b.at.compareTo(a.at));
      recents.value = marks;
      notifyListeners();
    } catch (_) {
      // A corrupt or absent record is simply an empty Continue listening.
    }
  }

  @override
  void dispose() {
    _sleepTimer?.cancel();
    AudioFocus.release(this);
    position.dispose();
    duration.dispose();
    recents.dispose();
    unawaited(_player?.dispose() ?? Future<void>.value());
    super.dispose();
  }
}

/// Chapters as this device can play them: a chapter already downloaded keeps
/// its file, the rest keep the address and headers the source gave.
List<AudiobookChapter> playableChapters(
  List<AudiobookChapter> chapters, {
  String? Function(int index)? localPath,
}) => [
  for (var i = 0; i < chapters.length; i++)
    if (localPath?.call(i) case final path? when path.isNotEmpty)
      AudiobookChapter(
        title: chapters[i].title,
        url: path,
        httpHeaders: chapters[i].httpHeaders,
      )
    else
      chapters[i],
];

/// `1:02:03` for hours, `12:03` below one — the shape a seek bar prints.
String clockOf(Duration d) {
  final seconds = d.inSeconds.remainder(60).toString().padLeft(2, '0');
  final minutes = d.inMinutes.remainder(60).toString().padLeft(2, '0');
  return d.inHours > 0 ? '${d.inHours}:$minutes:$seconds' : '${d.inMinutes}:$seconds';
}
