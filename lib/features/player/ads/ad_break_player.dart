import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:path_provider/path_provider.dart';

/// The ad's own mpv instance, kept warm alongside the film.
///
/// Two players run at once so the dissolve has two live textures to blend — the
/// film's frame keeps decoding underneath while the ad fades over it. mpv
/// cannot cross-fade a single stream, so the compositing is Flutter's.
///
/// The clip ships in the APK (ads must work on a downloaded title with no
/// network), and mpv is handed a real file path rather than an `asset://` URI,
/// which it does not open on every platform.
class AdBreakPlayer {
  AdBreakPlayer({this.assetPath = 'assets/ads/inhouse_ad.mp4'});

  final String assetPath;

  Player? _player;
  VideoController? _controller;
  Future<void>? _preparing;
  String? _file;

  /// Why the last attempt failed, for the on-screen notice. Null when healthy.
  String? lastError;

  final _done = StreamController<void>.broadcast();

  Player? get player => _player;
  VideoController? get controller => _controller;
  bool get ready => _player != null && _controller != null;

  Stream<void> get onCompleted => _done.stream;

  /// Creates the player and tries to decode the first frame, so the fade-in
  /// dissolves into pixels rather than into black. Best effort: the player is
  /// usable the moment it opens, and a first frame that never arrives must not
  /// block the break.
  Future<void> prepare() => _preparing ??= _prepare();

  Future<void> _prepare() async {
    if (_player != null) return;
    final file = await _materialise();
    if (file == null) {
      lastError = 'clip missing from the bundle';
      debugPrint('[ads] prepare failed: $lastError');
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
      debugPrint('[ads] ad player ready ($file)');
      await p.stream.width
          .firstWhere((w) => (w ?? 0) > 0)
          .timeout(const Duration(milliseconds: 900), onTimeout: () => null);
    } catch (e) {
      lastError = 'decoder refused the clip: $e';
      debugPrint('[ads] prepare failed: $lastError');
    }
  }

  Future<String?> _materialise() async {
    try {
      final dir = await getTemporaryDirectory();
      final target = File('${dir.path}/zangetsu-inhouse-ad.mp4');
      if (await target.exists() && await target.length() > 0) {
        return target.path;
      }
      final bytes = await rootBundle.load(assetPath);
      await target.writeAsBytes(bytes.buffer.asUint8List(), flush: true);
      return target.path;
    } catch (e) {
      lastError = 'could not unpack the clip: $e';
      return null;
    }
  }

  /// Plays from the top. Returns false when there is nothing to play, so the
  /// caller can say so instead of showing an empty overlay.
  ///
  /// Completes when the clip ends, or when it overruns its own length — a
  /// stalled decoder must not freeze the film behind it.
  Future<bool> play({Duration? expect}) async {
    await prepare();
    final p = _player;
    if (p == null) {
      debugPrint('[ads] play skipped: ${lastError ?? 'no player'}');
      return false;
    }
    try {
      await p.seek(Duration.zero);
      await p.setVolume(100);
      await p.play();
      await onCompleted.first.timeout(
        (expect ?? const Duration(seconds: 10)) + const Duration(seconds: 3),
        onTimeout: () {},
      );
      return true;
    } catch (e) {
      lastError = 'playback failed: $e';
      debugPrint('[ads] play failed: $lastError');
      return false;
    }
  }

  Future<void> stop() async {
    final p = _player;
    if (p == null) return;
    await p.setVolume(0);
    await p.pause();
  }

  Future<void> dispose() async {
    await _done.close();
    await _player?.dispose();
    _player = null;
    _controller = null;
    final file = _file;
    if (file != null) {
      try {
        await File(file).delete();
      } catch (_) {}
    }
  }
}
