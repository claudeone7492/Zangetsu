import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/hive/safe_box.dart';

/// Every place the in-house promo may appear. The placement, not the creative,
/// decides how often it is allowed: a card sitting in a list can be there
/// always, an interruption cannot.
enum AdPlacement {
  downloadGate,
  detailCard,
  pausePanel,
  homeHero,
  exitInterstitial,
  downloadsCard,
  inAppNotice,
}

class AdPromo {
  const AdPromo({
    required this.id,
    required this.kicker,
    required this.headline,
    required this.body,
    required this.cta,
  });

  final String id;

  /// The small label above the headline. Says what the promo is, not "ad".
  final String kicker;
  final String headline;
  final String body;
  final String cta;
}

/// The creatives ship with the app, so a promo works with no network and no
/// ad server. A second advertiser is the point at which this becomes a JSON
/// file fetched from somewhere; not before.
class AdCatalogue {
  static const promos = <AdPromo>[
    AdPromo(
      id: 'premium',
      kicker: 'Zangetsu Premium',
      headline: 'No breaks, ever.',
      body: 'Every promo you see can go away. One plan, every device.',
      cta: 'See plans',
    ),
    AdPromo(
      id: 'offline',
      kicker: 'Offline',
      headline: 'Download a whole season tonight.',
      body: 'Plane, train, bus. It plays with no signal at all.',
      cta: 'Browse titles',
    ),
    AdPromo(
      id: 'shorts',
      kicker: 'New',
      headline: 'Shorts, now in 4K.',
      body: 'Two-minute cuts from the shows you already follow.',
      cta: 'Watch shorts',
    ),
  ];

  static AdPromo pick(int seed) => promos[seed.abs() % promos.length];

  static AdPromo byId(String? id) =>
      promos.firstWhere((p) => p.id == id, orElse: () => promos.first);
}

/// Frequency rules, persisted so a restart does not reset them.
///
/// Only interruptions have a cooldown. A card that sits inside a list is part
/// of the layout and may be there every time; a route that takes the screen
/// away from the viewer may not.
///
/// The decision itself is synchronous: the stored times are read once at boot
/// by [load] and kept in memory, because the callers are tap handlers that
/// would otherwise put a box open between the tap and the ad. A tap that lands
/// before [load] finished simply sees "never shown" and lets the placement run.
class AdPlacementPolicy {
  static const boxName = 'ad_placements';

  static const Map<AdPlacement, Duration> cooldown = {
    AdPlacement.downloadGate: Duration(minutes: 30),
    AdPlacement.pausePanel: Duration(minutes: 15),
    AdPlacement.exitInterstitial: Duration(hours: 24),
    AdPlacement.inAppNotice: Duration(hours: 24),
  };

  static final Map<AdPlacement, DateTime> _shown = {};
  static Future<void>? _loading;

  /// Off in widget tests: the gate's ad needs a real video surface, so it would
  /// sit on its spinner forever and `pumpAndSettle` would never return. Tests
  /// that assert on the screen behind the gate turn it off here.
  @visibleForTesting
  static bool debugSkipGates = false;

  /// Reads the persisted show times. Call once at boot; [allowed] also works
  /// without it, on an empty cache.
  static Future<void> load() => _loading ??= _read();

  static Future<void> _read() async {
    try {
      final box = await openBoxSafely<dynamic>(boxName);
      for (final placement in cooldown.keys) {
        final last = box.get(placement.name);
        if (last is int) {
          _shown[placement] = DateTime.fromMillisecondsSinceEpoch(last);
        }
      }
    } catch (_) {
      // No box (fresh install, tests): every placement starts allowed.
    }
  }

  /// Whether [placement] may run right now. Sync so a tap never waits on disk.
  static bool allowed(AdPlacement placement) {
    if (debugSkipGates) return false;
    final window = cooldown[placement];
    if (window == null) return true;
    final at = _shown[placement];
    return at == null || DateTime.now().difference(at) >= window;
  }

  /// Records that [placement] ran, in memory now and on disk when it can.
  static void markShown(AdPlacement placement) {
    if (!cooldown.containsKey(placement)) return;
    _shown[placement] = DateTime.now();
    unawaited(_persist(placement));
  }

  static Future<void> _persist(AdPlacement placement) async {
    final at = _shown[placement];
    if (at == null) return;
    try {
      final box = await openBoxSafely<dynamic>(boxName);
      await box.put(placement.name, at.millisecondsSinceEpoch);
    } catch (_) {
      // Losing the record only means one extra promo after a restart.
    }
  }
}
