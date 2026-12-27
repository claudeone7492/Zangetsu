// A run of skips, and how the engine gets it. Ported from VyseTV (MPL-2.0):
// every press used to be its own exact seek, and a burst of them flushed the
// decoder hard enough to leave a phone or TV on a black screen. Now the bar
// follows every press at once and the engine gets one seek, to where the
// presses ended: the first press of a run still goes at once, so a single skip
// stays instant.

import 'dart:async';

/// Hands the engine one seek at a time, the newest target winning.
///
/// - A press while nothing is moving goes to the engine at once.
/// - Presses that follow while that seek is still on its way, or within [quiet] of the press
///   before, only move the target (the caller shows it on the bar).
/// - Once the presses have paused for [quiet], and the seek before has landed ([landed]: the
///   engine showed its first frame there) or [settleCap] has gone by, the newest target goes,
///   once.
class SeekBurst {
  SeekBurst(this._send, {this.quiet = const Duration(milliseconds: 500), this.settleCap = const Duration(seconds: 3)});

  final void Function(Duration to) _send;

  /// How long the presses must pause before the target they ended on goes.
  final Duration quiet;

  /// How long a seek may take to land before the next one goes anyway.
  final Duration settleCap;

  Duration? _pending; // where the presses are now, not yet handed over
  Duration? _sent; // the last target handed over
  bool _inFlight = false; // handed over and not landed yet
  Timer? _pressing; // runs for [quiet] after each press
  Timer? _landing; // runs for [settleCap] after each seek handed over

  /// Where the presses have got to and the engine has not been sent yet; null when nothing waits.
  Duration? get pending => _pending;

  /// The target last handed to the engine; null when none was.
  Duration? get sent => _sent;

  /// A seek was handed over and the engine has not shown its first frame there yet.
  bool get inFlight => _inFlight;

  /// A seek to [to] is asked for (a skip, a key, the bar, a chapter).
  void request(Duration to) {
    final calm = !_inFlight && _pending == null && _pressing == null;
    _pressing?.cancel();
    _pressing = Timer(quiet, () {
      _pressing = null;
      _check();
    });
    if (calm) return _go(to);
    _pending = to;
  }

  /// The engine has shown its first frame since the last seek it was handed (mpv's
  /// playback-restart; Media3's first rendered frame, which it says the same way).
  void landed() {
    if (!_inFlight) return;
    _inFlight = false;
    _landing?.cancel();
    _landing = null;
    _check();
  }

  /// A new video, or the page is going: nothing waits any more.
  void cancel() {
    _pressing?.cancel();
    _landing?.cancel();
    _pressing = _landing = null;
    _pending = _sent = null;
    _inFlight = false;
  }

  void _check() {
    final to = _pending;
    if (to == null || _pressing != null || _inFlight) return;
    _pending = null;
    // (the presses came back to where the engine already went)
    if (to == _sent) return;
    _go(to);
  }

  void _go(Duration to) {
    _inFlight = true;
    _sent = to;
    _landing?.cancel();
    _landing = Timer(settleCap, () {
      _landing = null;
      _inFlight = false;
      _check();
    });
    _send(to);
  }
}
