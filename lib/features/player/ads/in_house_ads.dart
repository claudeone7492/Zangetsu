import '../../../core/subscription/entitlement_cache.dart';

/// One place in a title's runtime where an in-house ad may interrupt.
class AdBreak {
  const AdBreak({required this.id, required this.at});

  /// Stable key for "this viewer has already seen it".
  final String id;

  /// Fraction of the runtime, 0..1.
  final double at;

  @override
  String toString() => 'AdBreak($id @ ${(at * 100).round()}%)';
}

class InHouseAdConfig {
  const InHouseAdConfig({
    this.enabled = true,
    this.breaks = const [
      AdBreak(id: 'quarter', at: 0.25),
      AdBreak(id: 'three-quarter', at: 0.75),
    ],
    this.minRuntime = const Duration(minutes: 20),
    this.landWindow = const Duration(seconds: 3),
    this.maxStep = const Duration(seconds: 15),
    // Off for the experiment build: the owner is entitled, so with this on the
    // break is skipped on the one device that matters for testing. Flip to true
    // before shipping.
    this.skipForSubscribers = false,
  });

  final bool enabled;
  final List<AdBreak> breaks;

  /// Shorter titles get no breaks at all: two ads in twenty minutes is already
  /// a lot, and in a three-minute short it is theft.
  final Duration minRuntime;

  /// Landing this soon after a break counts as arriving at it on purpose, so a
  /// deliberate seek onto the mark fires even from across the film.
  final Duration landWindow;

  /// A position step no larger than this is playback (or a fast-forward);
  /// anything bigger is a scrub, and a scrub over a break does not fire it.
  final Duration maxStep;

  final bool skipForSubscribers;
}

/// Decides when a break is due. Pure: no player, no storage, no timers, so the
/// rules can be pinned in tests without native playback.
///
/// Two ways to earn a break, because viewers reach a point in a film two ways:
/// playing through it (any step up to [InHouseAdConfig.maxStep]) or seeking
/// onto it (landing inside [InHouseAdConfig.landWindow]). A scrub that jumps
/// clean over the point earns nothing — but it is not remembered either, so
/// coming back to watch properly still gets the break.
class InHouseAdTracker {
  InHouseAdTracker({this.config = const InHouseAdConfig()});

  final InHouseAdConfig config;

  final Set<String> _shown = {};
  Duration? _last;
  bool _holding = false;

  bool get holding => _holding;

  bool shown(AdBreak b) => _shown.contains(b.id);

  /// The break that should interrupt at [position], or null.
  ///
  /// Returns a break at most once: it is recorded as shown before returning, so
  /// the per-frame position stream cannot fire the same break twice.
  AdBreak? tick(Duration position, Duration runtime, {required bool entitled}) {
    if (!config.enabled || _holding) return null;
    if (config.skipForSubscribers && entitled) return null;
    if (runtime <= Duration.zero || runtime < config.minRuntime) return null;
    if (position <= Duration.zero || position >= runtime) return null;

    final previous = _last;
    _last = position;

    for (final b in config.breaks) {
      if (_shown.contains(b.id)) continue;
      final target = Duration(
        microseconds: (runtime.inMicroseconds * b.at).round(),
      );
      final landed =
          position >= target && position < target + config.landWindow;
      final crossed =
          previous != null &&
          previous < target &&
          position >= target &&
          position - previous <= config.maxStep;
      if (landed || crossed) {
        _shown.add(b.id);
        return b;
      }
    }
    return null;
  }

  /// True while an ad is on screen, so the same tick cannot queue a second one.
  void hold() => _holding = true;

  void release() => _holding = false;

  /// A new title in the same player screen starts clean.
  void reset() {
    _shown.clear();
    _last = null;
    _holding = false;
  }
}

/// Subscribers are the reason the ad exists; they should never see it.
///
/// Read once when the player opens, not per frame: the cache lives in Hive.
Future<bool> viewerIsEntitled() async {
  try {
    final cached = await EntitlementCache.read();
    return cached?.identity.entitled ?? false;
  } catch (_) {
    return false;
  }
}
