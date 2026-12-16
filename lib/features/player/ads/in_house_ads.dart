import '../../../core/subscription/entitlement_cache.dart';

/// What the viewer is watching decides how many times we are allowed to
/// interrupt. A two-hour film can afford two breaks; a 24-minute episode
/// cannot afford even one.
enum AdContentKind { film, episode }

/// One place in a title's runtime where an ad may interrupt.
class AdSlot {
  const AdSlot(this.id, this.at);

  /// Stable key for "this viewer has already seen it".
  final String id;

  /// Fraction of the runtime, 0..1.
  final double at;

  String get label => '${(at * 100).round()}%';

  @override
  String toString() => 'AdSlot($id @ $label)';
}

class InHouseAdConfig {
  const InHouseAdConfig({
    this.enabled = true,
    this.filmSlots = const [AdSlot('film-quarter', .25), AdSlot('film-three-quarter', .75)],
    this.episodeSlots = const [AdSlot('episode-middle', .5)],
    this.filmMinRuntime = const Duration(minutes: 20),
    this.episodeMinRuntime = const Duration(minutes: 40),
    this.landWindow = const Duration(seconds: 3),
    this.maxStep = const Duration(seconds: 15),
    // Off on this experiment branch so the owner can see the ad on the one
    // device that matters. Flip to true before shipping: a subscriber paying
    // for the app should never meet an ad.
    this.skipForSubscribers = false,
  });

  final bool enabled;
  final List<AdSlot> filmSlots;
  final List<AdSlot> episodeSlots;

  /// A film earns its two breaks after twenty minutes. An episode has to reach
  /// forty before it earns its one — below that, two interruptions in half an
  /// hour is theft, and a season would be forty-eight of them.
  final Duration filmMinRuntime;
  final Duration episodeMinRuntime;

  /// Landing this soon after a slot counts as arriving on purpose, so a
  /// deliberate seek onto the mark fires even from across the title.
  final Duration landWindow;

  /// A step no larger than this is playback or a fast-forward; anything bigger
  /// is a scrub, and a scrub clean over a slot does not fire it.
  final Duration maxStep;

  final bool skipForSubscribers;

  List<AdSlot> slotsFor(AdContentKind kind) =>
      kind == AdContentKind.film ? filmSlots : episodeSlots;

  Duration minRuntimeFor(AdContentKind kind) =>
      kind == AdContentKind.film ? filmMinRuntime : episodeMinRuntime;
}

/// Decides when a break is due. Pure: no player, no storage, no timers, so the
/// rules can be pinned in tests without native playback.
///
/// Two ways to earn a break, because viewers reach a point two ways: playing
/// through it (any step up to [InHouseAdConfig.maxStep]) or seeking onto it
/// (landing inside [InHouseAdConfig.landWindow]). A scrub that jumps clean over
/// the point earns nothing — but it is not remembered either, so coming back to
/// watch properly still gets the break.
class InHouseAdTracker {
  InHouseAdTracker({this.config = const InHouseAdConfig()});

  final InHouseAdConfig config;

  final Set<String> _shown = {};
  Duration? _last;
  bool _holding = false;

  bool get holding => _holding;

  bool shown(AdSlot s) => _shown.contains(s.id);

  /// The break that should interrupt at [position], or null.
  ///
  /// Returns a break at most once: it is recorded as shown before returning, so
  /// the per-frame position stream cannot fire the same break twice.
  AdSlot? tick(
    Duration position,
    Duration runtime, {
    required AdContentKind kind,
    required bool entitled,
  }) {
    if (!config.enabled || _holding) return null;
    if (config.skipForSubscribers && entitled) return null;
    if (runtime <= Duration.zero || runtime < config.minRuntimeFor(kind)) {
      return null;
    }
    if (position <= Duration.zero || position >= runtime) return null;

    final previous = _last;
    _last = position;

    for (final s in config.slotsFor(kind)) {
      if (_shown.contains(s.id)) continue;
      final target = Duration(
        microseconds: (runtime.inMicroseconds * s.at).round(),
      );
      final landed = position >= target && position < target + config.landWindow;
      final crossed =
          previous != null &&
          previous < target &&
          position >= target &&
          position - previous <= config.maxStep;
      if (landed || crossed) {
        _shown.add(s.id);
        return s;
      }
    }
    return null;
  }

  /// True while an ad is on screen, so the same tick cannot queue a second one.
  void hold() => _holding = true;

  void release() => _holding = false;

  /// A new title — the next episode of a binge — starts clean, or episode two
  /// would inherit episode one's "already shown" and never serve a break.
  void reset() {
    _shown.clear();
    _last = null;
    _holding = false;
  }
}

/// Subscribers are the reason the ad exists; they should never see it.
///
/// Read once per title, not per frame: the cache lives in Hive.
Future<bool> viewerIsEntitled() async {
  try {
    final cached = await EntitlementCache.read();
    return cached?.identity.entitled ?? false;
  } catch (_) {
    return false;
  }
}
