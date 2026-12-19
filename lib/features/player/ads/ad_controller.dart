import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart' show rootBundle;
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:path_provider/path_provider.dart';

import 'ad_log.dart';

/// The life of one ad object, borrowed from AdMob's contract: an ad is loaded
/// ahead of time, shown once, and then spent. Reusing it is a bug, and a load
/// that fails is remembered rather than retried on every break.
enum AdState { idle, loading, ready, showing, spent, failed }

/// Owns the ad's decoder and nothing else. The surface it draws on belongs to
/// the route that shows it — a composited texture inside the player screen is
/// what failed before, and no amount of state machine fixes that.
///
/// The creative ships in the APK: a downloaded title must still have its break
/// with no network. mpv is handed a real file path rather than an `asset://`
/// URI, which it does not open on every platform.
class AdController {
  AdController({this.assetPath = 'assets/ads/inhouse_ad.mp4'});

  final String assetPath;

  AdState _state = AdState.idle;
  Player? _player;
  VideoController? _controller;
  Future<void>? _loading;
  String? _file;

  /// Why the last attempt failed, for the log. Null when healthy.
  String? lastError;

  final _done = StreamController<void>.broadcast();

  // AdMob's names, because they are the ones every ad integration already
  // speaks, and they cost nothing to keep.
  void Function()? onAdLoaded;
  void Function()? onAdShown;
  void Function()? onAdImpression;
  void Function()? onAdFailedToShow;
  void Function()? onAdDismissed;

  AdState get state => _state;
  VideoController? get controller => _controller;
  bool get isReady => _state == AdState.ready;

  /// Loads a fresh object. Cheap and idempotent: while one is in flight every
  /// caller waits on the same future, and a spent object is replaced.
  Future<bool> load() {
    if (_state == AdState.loading) return _loading!.then((_) => isReady);
    if (_state == AdState.ready || _state == AdState.showing) {
      return Future<bool>.value(true);
    }
    _state = AdState.loading;
    return (_loading = _load()).then((_) => isReady);
  }

  Future<void> _load() async {
    await _teardownPlayer();
    final file = await _materialise();
    if (file == null) {
      _state = AdState.failed;
      AdLog.log('load failed: ${lastError ?? 'unknown'}');
      return;
    }
    _file = file;
    try {
      final p = Player();
      final c = VideoController(p);
      await p.setVolume(0);
      await p.open(Media(file), play: false);
      _player = p;
      _controller = c;
      p.stream.completed.listen((done) {
        if (done && !_done.isClosed) _done.add(null);
      });
      _state = AdState.ready;
      AdLog.log('onAdLoaded (${_file!.split('/').last})');
      onAdLoaded?.call();
      // Best effort first frame, so the fade dissolves into pixels rather than
      // into black. A decoder that never emits one must not block the break.
      await p.stream.width
          .firstWhere((w) => (w ?? 0) > 0)
          .timeout(const Duration(milliseconds: 900), onTimeout: () => null);
    } catch (e) {
      lastError = 'decoder refused the clip: $e';
      _state = AdState.failed;
      AdLog.log('load failed: $lastError');
    }
  }

  Future<String?> _materialise() async {
    try {
      return await materialiseAdAsset(assetPath);
    } catch (e) {
      lastError = 'could not unpack the clip: $e';
      return null;
    }
  }

  /// Plays the ad once. Returns false when there was nothing to play, so the
  /// caller can dismiss instead of holding a black screen over the film.
  ///
  /// Completes when the clip ends, or when it overruns its own length — a
  /// stalled decoder must not freeze the film behind it.
  Future<bool> show({required Duration expect}) async {
    if (_state != AdState.ready) {
      lastError ??= 'not loaded (${_state.name})';
      AdLog.log('onAdFailedToShow: $lastError');
      onAdFailedToShow?.call();
      return false;
    }
    final p = _player;
    if (p == null) {
      onAdFailedToShow?.call();
      return false;
    }
    _state = AdState.showing;
    try {
      await p.seek(Duration.zero);
      await p.setVolume(100);
      await p.play();
      onAdShown?.call();
      onAdImpression?.call();
      await _done.stream.first.timeout(
        expect + const Duration(seconds: 3),
        onTimeout: () {},
      );
      // A closed stream (the caller disposed the ad mid-spot) is not a
      // failure; it is the route being dismissed early.
      _state = AdState.spent;
      return true;
    } on StateError {
      _state = AdState.spent;
      return true;
    } catch (e) {
      lastError = 'playback failed: $e';
      _state = AdState.failed;
      AdLog.log('onAdFailedToShow: $lastError');
      onAdFailedToShow?.call();
      return false;
    }
  }

  Future<void> _teardownPlayer() async {
    final p = _player;
    _player = null;
    _controller = null;
    if (p != null) {
      try {
        await p.dispose();
      } catch (_) {}
    }
  }

  Future<void> dispose() async {
    await _teardownPlayer();
    await _done.close();
    final file = _file;
    if (file != null) {
      try {
        await File(file).delete();
      } catch (_) {}
    }
    _state = AdState.idle;
  }
}

/// Unpacks the bundled creative to a real file and returns its path.
///
/// mpv does not open `asset://` URIs on every platform, and a downloaded title
/// must still be able to show its break with no network — so the clip ships in
/// the APK and is copied out once. Shared by the full-screen break and the
/// muted pane that plays beside a paused film.
Future<String?> materialiseAdAsset(
  String assetPath, {
  String fileName = 'zangetsu-inhouse-ad.mp4',
}) async {
  final dir = await getTemporaryDirectory();
  final target = File('${dir.path}/$fileName');
  if (await target.exists() && await target.length() > 0) return target.path;
  final bytes = await rootBundle.load(assetPath);
  await target.writeAsBytes(bytes.buffer.asUint8List(), flush: true);
  return target.path;
}
