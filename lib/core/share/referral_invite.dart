import 'package:hive_flutter/hive_flutter.dart';

import '../hive/safe_box.dart';
import '../subscription/subscription_models.dart';
import '../subscription/subscription_repository.dart';
import '../ui/global_messenger.dart';
import 'referral_link.dart';

/// Where a referral code that could not be applied yet is kept between launches.
abstract class PendingReferralStore {
  Future<String?> read();
  Future<void> write(String code);
  Future<void> clear();
}

/// [PendingReferralStore] on Hive, next to the app's other small stores.
class HivePendingReferralStore implements PendingReferralStore {
  static const String boxName = 'referral_invite';
  static const String _key = 'pendingCode';

  Future<Box<dynamic>> _box() async => Hive.isBoxOpen(boxName)
      ? Hive.box<dynamic>(boxName)
      : await openBoxSafely<dynamic>(boxName);

  @override
  Future<String?> read() async {
    final raw = (await _box()).get(_key);
    return raw is String ? raw : null;
  }

  @override
  Future<void> write(String code) async => (await _box()).put(_key, code);

  @override
  Future<void> clear() async => (await _box()).delete(_key);
}

/// Applies the referral code a link carried, and keeps one it could not apply
/// yet.
///
/// The invite page hands off `zangetsu://referral?code=…`, and a fresh install
/// can receive that before the device is registered or before there is any
/// network. A code that cannot be applied yet is parked in a store and retried
/// on the next launch: the invite is only worth anything if it survives the
/// install, and the person who shared it has no way to re-send it.
class ReferralInvite {
  ReferralInvite({
    required SubscriptionApi api,
    PendingReferralStore? store,
    void Function(String message)? notify,
  }) : _api = api,
       _store = store ?? HivePendingReferralStore(),
       _notify = notify ?? showGlobalSnack;

  final SubscriptionApi _api;
  final PendingReferralStore _store;
  final void Function(String message) _notify;

  /// Applies [rawCode] and reports the outcome. Returns null when the code was
  /// rejected locally or the server could not be reached.
  Future<ReferralResult?> apply(String rawCode) async {
    final code = ReferralLink.normalize(rawCode);
    if (code == null) {
      _notify('That referral link is not valid.');
      return null;
    }
    return _apply(code, announce: true);
  }

  /// Retries a code parked by an earlier launch. Silent unless it lands.
  Future<void> retryPending() async {
    final code = ReferralLink.normalize(await _read());
    if (code != null) await _apply(code, announce: false);
  }

  /// Whether an invite is already parked and waiting to be applied.
  Future<bool> hasPending() async => await _read() != null;

  Future<ReferralResult?> _apply(String code, {required bool announce}) async {
    ReferralResult? result;
    try {
      result = await _api.applyReferralCode(code);
    } catch (_) {
      result = null;
    }
    // Null is a transport failure (offline, server down). `invalid_fingerprint`
    // means the device row does not exist yet — both are worth retrying, so the
    // code survives instead of being lost with the link.
    if (result == null || result.error == 'invalid_fingerprint') {
      await _write(code);
      if (announce) {
        _notify('Invite saved. It applies as soon as this device is online.');
      }
      return result;
    }
    // Everything else is final: applied, or refused for a reason that will not
    // change (own code, already referred, already subscribed).
    await _clear();
    if (result.ok) {
      _notify('Invite applied — ${result.percent}% off your next month.');
    } else if (announce) {
      _notify(result.message);
    }
    return result;
  }

  Future<String?> _read() async {
    try {
      return await _store.read();
    } catch (_) {
      return null;
    }
  }

  Future<void> _write(String code) async {
    try {
      await _store.write(code);
    } catch (_) {
      // A failed write costs a retry, not the feature.
    }
  }

  Future<void> _clear() async {
    try {
      await _store.clear();
    } catch (_) {}
  }
}
