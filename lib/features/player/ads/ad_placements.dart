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
class AdPlacementPolicy {
  static const boxName = 'ad_placements';

  static const Map<AdPlacement, Duration> cooldown = {
    AdPlacement.downloadGate: Duration(minutes: 30),
    AdPlacement.pausePanel: Duration(minutes: 15),
    AdPlacement.exitInterstitial: Duration(hours: 24),
    AdPlacement.inAppNotice: Duration(hours: 24),
  };

  static Future<bool> allow(AdPlacement placement) async {
    final window = cooldown[placement];
    if (window == null) return true;
    try {
      final box = await openBoxSafely<dynamic>(boxName);
      final last = box.get(placement.name);
      if (last is! int) return true;
      final at = DateTime.fromMillisecondsSinceEpoch(last);
      return DateTime.now().difference(at) >= window;
    } catch (_) {
      return true;
    }
  }

  static Future<void> markShown(AdPlacement placement) async {
    if (!cooldown.containsKey(placement)) return;
    try {
      final box = await openBoxSafely<dynamic>(boxName);
      await box.put(placement.name, DateTime.now().millisecondsSinceEpoch);
    } catch (_) {}
  }
}
