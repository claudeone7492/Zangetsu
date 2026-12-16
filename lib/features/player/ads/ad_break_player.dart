import 'dart:async';
import 'dart:io';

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
  final _done = StreamController<void>.broadcast();

  Player? get player => _player;
  VideoController? get controller => _controller;
  bool get ready => _player != null && _controller != null;

  Stream<void> get onCompleted => _done.stream;

  /// Creates the player and decodes the first frame, so the fade-in dissolves
  /// into pixels rather than into black.
  Future<void> prepare() => _preparing ??= _prepare();

  Future<void> _prepare() async {
    final file = await _materialise();
    if (file == null) return;
    _file = file;
    final p = Player();
    final c = VideoController(p);
    await p.setVolume(0);
    await p.open(Media(file), play: false);
    // mpv reports the decoded width once the stream is ready; a paused player
    // still paints that first frame into its texture.
    await p.stream.width.firstWhere((w) => w != null).timeout(
      const Duration(seconds: 8),
      onTimeout: () => null,
    );
    _player = p;
    _controller = c;
    p.stream.completed.listen((done) {
      if (done) _done.add(null);
    });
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
    } catch (_) {
      return null;
    }
  }

  /// Plays from the top. Completes when the clip ends, the caller stops it, or
  /// the clip overruns its own length (a stalled decoder must not freeze the
  /// film behind it).
  Future<void> play({Duration? expect}) async {
    final p = _player;
    if (p == null) return;
    await p.seek(Duration.zero);
    await p.setVolume(100);
    await p.play();
    await onCompleted.first.timeout(
      (expect ?? const Duration(seconds: 10)) + const Duration(seconds: 3),
      onTimeout: () {},
    );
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
