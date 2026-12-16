import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:media_kit_video/media_kit_video.dart';

import 'ad_controller.dart';
import 'ad_log.dart';
import 'ad_placements.dart';

/// Shows the ad on its own surface, the way AdMob shows one in its own
/// activity: a full-screen opaque route that owns the window while it is up.
///
/// The route's background is the film's last frame, captured before the push,
/// so the ad dissolves over the exact picture the viewer was watching. The film
/// keeps its texture underneath but is paused and hidden — one moving decoder
/// at a time, which is the whole point.
Future<void> showAdBreak({
  required BuildContext context,
  required AdController ad,
  required Uint8List? frozenFrame,
  required Duration expect,
  required String label,
  Duration? skipAfter,
}) async {
  final controller = ad.controller;
  if (controller == null) {
    AdLog.log('onAdFailedToShow: no surface (${ad.lastError ?? ad.state.name})');
    ad.onAdFailedToShow?.call();
    return;
  }
  await Navigator.of(context, rootNavigator: true).push<void>(
    PageRouteBuilder<void>(
      opaque: true,
      barrierDismissible: false,
      transitionDuration: const Duration(milliseconds: 240),
      reverseTransitionDuration: const Duration(milliseconds: 240),
      pageBuilder: (_, _, _) => AdBreakScreen(
        ad: ad,
        controller: controller,
        frozenFrame: frozenFrame,
        expect: expect,
        label: label,
        skipAfter: skipAfter,
      ),
      transitionsBuilder: (_, animation, _, child) =>
          FadeTransition(opacity: animation, child: child),
    ),
  );
}

class AdBreakScreen extends StatefulWidget {
  const AdBreakScreen({
    super.key,
    required this.ad,
    required this.controller,
    required this.frozenFrame,
    required this.expect,
    required this.label,
    this.skipAfter,
  });

  final AdController ad;
  final VideoController controller;
  final Uint8List? frozenFrame;
  final Duration expect;
  final String label;

  /// When set, a Close control appears this long into the spot. Used for the
  /// exit placement, where the viewer has already decided to leave.
  final Duration? skipAfter;

  @override
  State<AdBreakScreen> createState() => _AdBreakScreenState();
}

class _AdBreakScreenState extends State<AdBreakScreen> {
  bool _visible = false;
  bool _closed = false;
  bool _canClose = false;
  Duration _left = Duration.zero;
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    _left = widget.expect;
    WidgetsBinding.instance.addPostFrameCallback((_) => _run());
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  Future<void> _run() async {
    if (!mounted) return;
    _startTicker();
    final skip = widget.skipAfter;
    if (skip != null) {
      Timer(skip, () {
        if (mounted) setState(() => _canClose = true);
      });
    }
    setState(() => _visible = true);

    final played = await widget.ad.show(expect: widget.expect);
    if (!mounted) return;

    if (!played) {
      // Nothing decoded: leave immediately rather than hold a black frame over
      // the film. The caller resumes from where it paused.
      await Future<void>.delayed(const Duration(milliseconds: 500));
      if (mounted) _close();
      return;
    }

    setState(() => _visible = false);
    await Future<void>.delayed(const Duration(milliseconds: 420));
    if (mounted) _close();
  }

  void _startTicker() {
    final started = DateTime.now();
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(milliseconds: 200), (t) {
      if (!mounted) return t.cancel();
      final left = widget.expect - DateTime.now().difference(started);
      if (left <= Duration.zero) {
        t.cancel();
        if (_left != Duration.zero) setState(() => _left = Duration.zero);
        return;
      }
      setState(() => _left = left);
    });
  }

  void _close() {
    if (_closed) return;
    _closed = true;
    _ticker?.cancel();
    widget.ad.onAdDismissed?.call();
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final progress = widget.expect.inMilliseconds == 0
        ? 1.0
        : (1 - _left.inMilliseconds / widget.expect.inMilliseconds)
              .clamp(0.0, 1.0);

    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Stack(
          fit: StackFit.expand,
          children: [
            if (widget.frozenFrame != null)
              Image.memory(
                widget.frozenFrame!,
                fit: BoxFit.cover,
                gaplessPlayback: true,
                filterQuality: FilterQuality.medium,
              ),
            const ColoredBox(color: Color.fromRGBO(0, 0, 0, 0.55)),
            AnimatedOpacity(
              opacity: _visible ? 1 : 0,
              duration: const Duration(milliseconds: 400),
              curve: Curves.easeInOut,
              child: Video(
                controller: widget.controller,
                controls: NoVideoControls,
                fit: BoxFit.contain,
                fill: Colors.black,
              ),
            ),
            if (_visible)
              Positioned(
                left: 20,
                top: 20,
                child: SafeArea(
                  child: _Pill(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFE0405F),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: const Text(
                          'Ad',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            letterSpacing: .4,
                            color: Colors.white,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '${_left.inSeconds.clamp(0, 99) + 1}s',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: Colors.white,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            if (_visible)
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: SizedBox(
                  height: 3,
                  child: ColoredBox(
                    color: const Color(0x33FFFFFF),
                    child: FractionallySizedBox(
                      alignment: Alignment.centerLeft,
                      widthFactor: progress,
                      child: const ColoredBox(color: Color(0xFFE0405F)),
                    ),
                  ),
                ),
              ),
            if (_canClose)
              Positioned(
                right: 16,
                top: 16,
                child: SafeArea(
                  child: TextButton(
                    onPressed: _close,
                    style: TextButton.styleFrom(
                      backgroundColor: const Color(0x66000000),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                    ),
                    child: const Text('Close'),
                  ),
                ),
              ),
            if (_visible)
              Positioned(
                right: 20,
                bottom: 24,
                child: SafeArea(
                  child: Text(
                    'Your film resumes after this',
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.white.withValues(alpha: .7),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 5, 12, 5),
      decoration: BoxDecoration(
        color: const Color.fromRGBO(0, 0, 0, 0.62),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: const Color(0x24FFFFFF)),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: children),
    );
  }
}

/// Plays the creative on demand — the destination of a promo card's call to
/// action. A throwaway controller, because this is a one-off tap rather than a
/// scheduled break.
Future<void> playPromoNow(BuildContext context, {AdPromo? promo}) async {
  final ad = AdController();
  await ad.load();
  if (!context.mounted) {
    await ad.dispose();
    return;
  }
  await showAdBreak(
    context: context,
    ad: ad,
    frozenFrame: null,
    expect: const Duration(seconds: 7),
    label: promo?.id ?? 'promo',
  );
  await ad.dispose();
}

/// Runs [work] behind the ad, so a wait the viewer was going to spend staring at
/// a spinner pays for the break instead of being added to it.
///
/// The ad is not cut short when [work] finishes early: the deal is a full spot
/// in exchange for the resolve happening out of sight.
Future<T> runBehindAd<T>({
  required BuildContext context,
  required Future<T> work,
  Duration expect = const Duration(seconds: 7),
  String label = 'gate',
  Duration? skipAfter,
}) async {
  final ad = AdController();
  await ad.load();
  if (!context.mounted) return work;
  final shown = showAdBreak(
    context: context,
    ad: ad,
    frozenFrame: null,
    expect: expect,
    label: label,
    skipAfter: skipAfter,
  );
  try {
    return await work;
  } finally {
    await shown;
    await ad.dispose();
  }
}
