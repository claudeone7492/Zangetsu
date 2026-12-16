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
    this.window = const Duration(seconds: 2),
    this.skipForSubscribers = true,
  });

  final bool enabled;
  final List<AdBreak> breaks;

  /// Shorter titles get no breaks at all: two ads in twenty minutes is already
  /// a lot, and in a three-minute short it is theft.
  final Duration minRuntime;

  /// How far past a break the position may drift and still count as "we just
  /// crossed it". A seek landing beyond this window counts as skipped —
  /// scrubbing forward must not be punished with an ad.
  final Duration window;

  final bool skipForSubscribers;
}

/// Decides when a break is due. Pure: no player, no storage, no timers, so the
/// rules can be pinned in tests without native playback.
class InHouseAdTracker {
  InHouseAdTracker({this.config = const InHouseAdConfig()});

  final InHouseAdConfig config;

  final Set<String> _shown = {};
  bool _holding = false;

  bool get holding => _holding;

  bool shown(AdBreak b) => _shown.contains(b.id);

  /// The break that should interrupt at [position], or null.
  ///
  /// Returns a break at most once: it is recorded as shown before returning, so
  /// the per-frame position stream cannot fire the same break twice.
  AdBreak? tick(
    Duration position,
    Duration runtime, {
    required bool entitled,
  }) {
    if (!config.enabled || _holding) return null;
    if (config.skipForSubscribers && entitled) return null;
    if (runtime <= Duration.zero || runtime < config.minRuntime) return null;
    if (position <= Duration.zero || position >= runtime) return null;

    for (final b in config.breaks) {
      if (_shown.contains(b.id)) continue;
      final target = Duration(
        microseconds: (runtime.inMicroseconds * b.at).round(),
      );
      if (position >= target && position < target + config.window) {
        _shown.add(b.id);
        return b;
      }
      // Past the window without having seen it: the viewer skipped over it.
      if (position >= target + config.window) _shown.add(b.id);
    }
    return null;
  }

  /// True while an ad is on screen, so the same tick cannot queue a second one.
  void hold() => _holding = true;

  void release() => _holding = false;

  /// A new title in the same player screen starts clean.
  void reset() {
    _shown.clear();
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
