import 'dart:async';

import 'package:flutter/foundation.dart';

import 'telegram_source.dart';

/// A paged list of videos: one call per page, and [done] once the backend has
/// no older posts. VyseTV names this shape `TgVideoList`, and the feed below
/// asks it for pages one at a time.
abstract class TgVideoList {
  Future<List<TelegramStream>> more();
  bool get done;
}

/// The screen's feed: what has been read so far, and one more page per call.
///
/// Ported from VyseTV's `TgVideoFeed`. Two things it carries that a plain
/// `FutureBuilder` cannot: a run counter, so a search typed while a page is in
/// flight cannot append the old query's results to the new list, and an error
/// that keeps the videos already read while offering a retry from the same
/// cursor.
class TgVideoFeed extends ChangeNotifier {
  TgVideoList? _list;
  final List<TelegramStream> _videos = <TelegramStream>[];
  bool _loading = false;
  String? _error;
  int _run = 0;

  /// The videos read so far, newest first.
  List<TelegramStream> get videos => List.unmodifiable(_videos);

  bool get loading => _loading;

  /// The last failure, or null. The videos already read stay on screen.
  String? get error => _error;

  /// True once the backend answered that there are no older posts.
  bool get done => _list?.done ?? true;

  /// Whether [start] has been given a list at all, so the empty state can wait
  /// for the first page instead of flashing "nothing here".
  bool get started => _list != null;

  bool get isEmpty => _videos.isEmpty && !_loading && started && _error == null;

  /// Starts over on [list], or on nothing when it is null.
  void start(TgVideoList? list) {
    _run++;
    _list = list;
    _videos.clear();
    _error = null;
    _loading = false;
    notifyListeners();
    if (list != null) unawaited(more());
  }

  /// Reads one more page. Safe to call while loading or done: it does nothing.
  Future<void> more() async {
    final list = _list;
    if (list == null || _loading || list.done || _error != null) return;
    final run = _run;
    _loading = true;
    notifyListeners();
    try {
      final page = await list.more();
      if (run != _run) return;
      _videos.addAll(page);
    } catch (e) {
      if (run != _run) return;
      _error = e is TelegramException ? e.message : '$e';
    }
    _loading = false;
    notifyListeners();
  }

  /// After a failure: the same list, from where it stopped.
  void retry() {
    _error = null;
    unawaited(more());
  }

  /// How many times [start] has run. Lets a test prove a stale page is dropped.
  @visibleForTesting
  int get run => _run;
}
