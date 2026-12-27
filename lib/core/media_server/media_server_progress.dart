import 'media_server_api.dart';
import 'media_server_models.dart';

/// Keeps a media server told where playback is.
///
/// Jellyfin decides what sits in "Continue watching" and what counts as watched
/// from the reports this class makes, and from nothing else. The app's own
/// `ResumeStore` is invisible to it, which is why a half-watched film advanced
/// the local resume point and never moved the server's row. The player owns the
/// clock, so it pushes: [started] once, [update] on every position tick,
/// [paused] when the viewer holds, [stopped] when the screen goes away.
///
/// Nothing here throws. A server that drops out mid-film must not take playback
/// with it, so every report is best-effort and the last failure is left in
/// [lastError] for diagnostics rather than raised at the caller.
///
/// ## Wiring it into the player (lane A)
///
/// One instance per item. Build it where the player is opened and hand it to
/// `PlayerScreen`:
///
/// ```dart
/// // lib/features/media_servers/media_server_play.dart
/// progress: MediaServerProgress(
///   server: server,
///   item: item,
///   client: client,
///   mediaSourceId: target.mediaSourceId,
/// ),
/// ```
///
/// The player then makes three calls and needs no other knowledge of Jellyfin:
///
/// ```dart
/// // once playback really starts (initState, or the first position tick):
/// progress?.started(position: widget.resumePosition);
/// // on the one-per-second position stream — safe to call on every tick:
/// progress?.update(position);
/// // where it pauses, and where it goes away:
/// progress?.paused(position);
/// unawaited(progress?.stopped(position: position));
/// ```
///
/// When the player moves to the next episode, call `stopped()` on the current
/// instance and build a new one for the new item: the reports are per-item.
class MediaServerProgress {
  MediaServerProgress({
    required this.server,
    required this.item,
    required MediaServerApi client,
    this.mediaSourceId,
    Duration? runTime,
    this.reportEvery = const Duration(seconds: 10),
    this.watchedAfter = 0.9,
    DateTime Function()? now,
  }) : _client = client,
       runTime = runTime ?? item.runTime,
       _now = now ?? DateTime.now;

  final MediaServer server;
  final MediaItem item;
  final MediaServerApi _client;

  /// The source the server handed out for this play, when it named one.
  final String? mediaSourceId;

  /// How long the item runs, which is what decides whether a stop was "the
  /// end". Defaults to the item's own runtime; null when the server did not
  /// say, in which case the item is never assumed finished.
  final Duration? runTime;

  /// The least time between [update] reports. Jellyfin's own clients report
  /// every ten seconds; anything faster only costs the server work.
  final Duration reportEvery;

  /// The fraction of [runTime] at which a stop counts as watched. Jellyfin's
  /// default "played" threshold is 90%.
  final double watchedAfter;

  final DateTime Function() _now;

  /// The last report the server refused, or null while they are landing.
  String? lastError;

  DateTime? _reportedAt;
  Duration _reportedPosition = Duration.zero;
  bool _reporting = false;
  bool _started = false;
  bool _closed = false;
  bool? _stoppedAsWatched;

  /// True once [started] has been reported, so ticks before it are ignored.
  bool get isStarted => _started;

  /// The last position the server has been told about.
  Duration get reportedPosition => _reportedPosition;

  /// Opens the session. Call once, from the position playback actually began
  /// at, so the server's resume point matches the player's.
  Future<void> started({Duration position = Duration.zero}) async {
    if (_closed) return;
    _started = true;
    _reportedAt = _now();
    _reportedPosition = position;
    await _report(PlaybackReport.started, position);
  }

  /// Pushes [position] if [reportEvery] has passed since the last push.
  ///
  /// Safe to call on every tick: until a report is due this is a clock
  /// comparison, and a report already in flight is not stacked behind. The
  /// future is done when the report lands; callers that do not care may drop it.
  Future<void> update(Duration position) async {
    if (_closed || !_started || _reporting) return;
    final at = _reportedAt;
    if (at != null && _now().difference(at) < reportEvery) return;
    _reportedAt = _now();
    _reportedPosition = position;
    _reporting = true;
    try {
      await _report(PlaybackReport.progress, position);
    } finally {
      _reporting = false;
    }
  }

  /// Playback is held at [position]. Sent whatever the throttle says, because
  /// this is the report that leaves an exact resume point behind.
  Future<void> paused(Duration position) async {
    if (_closed) return;
    _reportedAt = _now();
    _reportedPosition = position;
    await _report(PlaybackReport.paused, position);
  }

  /// Playback is over at [position]. Closes the session and answers whether it
  /// got far enough to count as watched.
  ///
  /// [watched] overrides the decision; left out, it is read from [position]
  /// against [runTime] and [watchedAfter]. A finished item is marked watched on
  /// the server, which is what moves it out of Continue watching. Repeated calls
  /// are answered from the first one and report nothing further.
  Future<bool> stopped({
    Duration position = Duration.zero,
    bool? watched,
  }) async {
    if (_stoppedAsWatched case final finished?) return finished;
    final finished = watched ?? _finished(position);
    _stoppedAsWatched = finished;
    _closed = true;
    _reportedAt = _now();
    _reportedPosition = position;
    await _report(PlaybackReport.stopped, position);
    if (finished) await markWatched(true);
    return finished;
  }

  /// Marks the item watched, or unwatched when [watched] is false. This is the
  /// flag the server's own apps read; a finished play sets it on its way out.
  Future<void> markWatched(bool watched) async {
    try {
      await _client.setPlayed(server, item.id, watched);
      lastError = null;
    } catch (error) {
      lastError = '$error';
    }
  }

  bool _finished(Duration position) {
    final total = runTime;
    if (total == null || total <= Duration.zero) return false;
    return position.inMicroseconds >= total.inMicroseconds * watchedAfter;
  }

  Future<void> _report(PlaybackReport report, Duration position) async {
    try {
      await _client.reportPlayback(
        server,
        item.id,
        report: report,
        position: position,
        mediaSourceId: mediaSourceId,
      );
      lastError = null;
    } catch (error) {
      // Anything at all: a beacon must never be the reason a film stops.
      lastError = '$error';
    }
  }
}
