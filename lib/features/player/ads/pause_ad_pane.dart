import 'dart:async';

import 'package:flutter/material.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';

import 'ad_controller.dart';
import 'ad_log.dart';

/// The bundled creative is 368×656 — portrait — so the pane is sized off its
/// height. A 16:9 box would letterbox it into a strip.
const double kPauseAdAspect = 368 / 656;

/// Pane size for a surface. Tall enough to read on a landscape film, capped so
/// it never takes more than a third of a portrait screen's width.
Size pauseAdSize(Size surface) {
  final maxH = surface.height.isFinite ? surface.height : 320.0;
  final maxW = surface.width.isFinite ? surface.width : 220.0;
  var h = (maxH * 0.52).clamp(96.0, 420.0);
  var w = h * kPauseAdAspect;
  final widthCap = maxW * 0.34;
  if (w > widthCap) {
    w = widthCap;
    h = w / kPauseAdAspect;
  }
  return Size(w, h);
}

/// The in-house spot, playing muted in the corner of a paused film.
///
/// The pause placement used to be a card across the top with a button on it,
/// which read as a banner and covered the frame the viewer had stopped on. This
/// is the same promo as a small silent loop on the right: the frame stays the
/// subject, and nothing has to be tapped for the ad to be seen.
class PauseAdPane extends StatefulWidget {
  const PauseAdPane({
    super.key,
    this.assetPath = 'assets/ads/inhouse_ad.mp4',
    this.onTap,
  });

  final String assetPath;

  /// Tapping the pane opens the promo full screen, the same destination the old
  /// card's button had. Optional: the pane is watchable without it.
  final VoidCallback? onTap;

  @override
  State<PauseAdPane> createState() => _PauseAdPaneState();
}

class _PauseAdPaneState extends State<PauseAdPane> {
  Player? _player;
  VideoController? _controller;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    unawaited(_start());
  }

  Future<void> _start() async {
    String? file;
    try {
      file = await materialiseAdAsset(widget.assetPath);
    } catch (e) {
      AdLog.log('pause pane could not unpack the clip: $e');
    }
    if (file == null) {
      if (mounted) setState(() => _failed = true);
      return;
    }
    if (!mounted) return;
    try {
      final p = Player();
      final c = VideoController(p);
      await p.setVolume(0);
      await p.setPlaylistMode(PlaylistMode.loop);
      await p.open(Media(file), play: true);
      if (!mounted) {
        unawaited(p.dispose());
        return;
      }
      setState(() {
        _player = p;
        _controller = c;
      });
    } catch (e) {
      AdLog.log('pause pane could not start: $e');
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  void dispose() {
    final p = _player;
    _player = null;
    _controller = null;
    if (p != null) unawaited(p.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    if (_failed || controller == null) return const SizedBox.shrink();
    return LayoutBuilder(
      builder: (context, c) {
        final size = pauseAdSize(Size(c.maxWidth, c.maxHeight));
        return GestureDetector(
          onTap: widget.onTap,
          child: Container(
            width: size.width,
            height: size.height,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: Colors.black,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.white24),
              boxShadow: const [
                BoxShadow(
                  color: Colors.black54,
                  blurRadius: 16,
                  spreadRadius: 2,
                ),
              ],
            ),
            child: Stack(
              fit: StackFit.expand,
              children: [
                Video(controller: controller, controls: NoVideoControls),
                const Positioned(
                  left: 6,
                  bottom: 4,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: Colors.black54,
                      borderRadius: BorderRadius.all(Radius.circular(4)),
                    ),
                    child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                      child: Text(
                        'Promoted',
                        style: TextStyle(
                          fontSize: 9,
                          color: Colors.white70,
                          letterSpacing: 0.3,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
