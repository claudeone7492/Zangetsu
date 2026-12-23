import '../di/injector.dart';
import '../subscription/subscription_repository.dart';

/// The device's own referral code, so a shared title can credit whoever sent
/// it.
///
/// Resolved once per launch and only when something asks for it: the code is a
/// server round trip, and a share must still work when it fails, so a null
/// result simply produces a link without the code.
class MyReferralCode {
  const MyReferralCode._();

  static String? _cached;
  static Future<String?>? _inflight;

  static Future<String?> current() {
    final cached = _cached;
    if (cached != null) return Future.value(cached);
    return _inflight ??= _load();
  }

  static Future<String?> _load() async {
    try {
      final summary = await sl<SubscriptionApi>().referralSummary();
      final code = summary?.code;
      if (code == null || code.isEmpty) return null;
      return _cached = code;
    } catch (_) {
      // Not registered (tests), offline, or an older backend: a share without
      // a code is still a share, so this is retried on the next one.
      return null;
    } finally {
      _inflight = null;
    }
  }

  static void resetForTest() {
    _cached = null;
    _inflight = null;
  }
}
