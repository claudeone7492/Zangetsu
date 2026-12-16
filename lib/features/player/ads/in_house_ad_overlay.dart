import 'package:flutter/material.dart';
import 'package:media_kit_video/media_kit_video.dart';

/// The ad, dissolved over the paused film.
///
/// Opacity is animated rather than swapped, because a cut is what makes an
/// in-house ad feel bolted on: the film's last frame stays visible underneath
/// while the ad fades in over [fade], and the same frame is still there when it
/// fades back out.
class InHouseAdOverlay extends StatelessWidget {
  const InHouseAdOverlay({
    super.key,
    required this.visible,
    required this.controller,
    required this.remaining,
    this.total = const Duration(seconds: 7),
    this.fade = const Duration(milliseconds: 400),
    this.label = 'Ad',
  });

  final bool visible;
  final VideoController? controller;
  final Duration remaining;
  final Duration total;
  final Duration fade;
  final String label;

  @override
  Widget build(BuildContext context) {
    final progress = total.inMilliseconds == 0
        ? 0.0
        : (1 - remaining.inMilliseconds / total.inMilliseconds).clamp(0.0, 1.0);
    return IgnorePointer(
      ignoring: !visible,
      child: AnimatedOpacity(
        opacity: visible ? 1 : 0,
        duration: fade,
        curve: Curves.easeInOut,
        child: ColoredBox(
          color: Colors.black,
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (controller != null)
                // Contain, not cover: this clip is 9:16, so a cover fit would
                // crop it to a sliver of a 16:9 frame.
                Video(controller: controller!, fit: BoxFit.contain),
              Positioned(
                left: 16,
                top: 16,
                child: _Pill(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        label,
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.12 * 11,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        _clock(remaining),
                        style: const TextStyle(
                          fontSize: 11,
                          color: Colors.white70,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: LinearProgressIndicator(
                  value: progress,
                  minHeight: 2,
                  backgroundColor: Colors.white24,
                  valueColor: const AlwaysStoppedAnimation(Colors.white),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static String _clock(Duration d) {
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '0:$s';
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        child: DefaultTextStyle.merge(
          style: const TextStyle(color: Colors.white),
          child: child,
        ),
      ),
    );
  }
}

/// A short-lived line of text over the film: what just happened, and why.
///
/// Exists because a break that silently declines to fire is indistinguishable
/// from a bug, and this is the only channel a release build can shout through.
class AdNoticePill extends StatelessWidget {
  const AdNoticePill({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return _Pill(
      child: Text(
        text,
        style: const TextStyle(fontSize: 12, color: Colors.white),
      ),
    );
  }
}
