import 'package:flutter_test/flutter_test.dart';
import 'package:watch_app/core/share/referral_invite.dart';
import 'package:watch_app/core/subscription/subscription_models.dart';

import '../../support/fake_subscription_api.dart';

/// Stands in for the Hive box so the invite rules can be tested without disk.
class _MemoryStore implements PendingReferralStore {
  String? code;

  @override
  Future<String?> read() async => code;

  @override
  Future<void> write(String value) async => code = value;

  @override
  Future<void> clear() async => code = null;
}

void main() {
  late FakeSubscriptionApi api;
  late _MemoryStore store;
  late List<String> said;
  late ReferralInvite invite;

  setUp(() {
    api = FakeSubscriptionApi();
    store = _MemoryStore();
    said = [];
    invite = ReferralInvite(api: api, store: store, notify: said.add);
  });

  test('applies the code a link carried, in its bare form', () async {
    api.referralResult = const ReferralResult(ok: true);

    final result = await invite.apply('zang-abc123');

    expect(result?.ok, isTrue);
    expect(api.lastReferralCode, 'ZANGABC123');
    expect(store.code, isNull);
    expect(said.single, contains('25%'));
  });

  test('keeps the code when the server cannot be reached', () async {
    api.referralResult = null;

    final result = await invite.apply('ZANG-ABC123');

    expect(result, isNull);
    expect(store.code, 'ZANGABC123');
    expect(said.single, contains('saved'));
  });

  test('keeps the code while the device row does not exist yet', () async {
    api.referralResult = const ReferralResult(
      ok: false,
      error: 'invalid_fingerprint',
    );

    await invite.apply('ZANG-ABC123');

    expect(store.code, 'ZANGABC123');
  });

  test('drops the code when the refusal is final, and says why', () async {
    store.code = 'ZANGOLD123';
    api.referralResult = const ReferralResult(ok: false, error: 'own_code');

    await invite.apply('ZANG-ABC123');

    expect(store.code, isNull);
    expect(said.single, "You can't use your own code.");
  });

  test('a link with no usable code never reaches the server', () async {
    await invite.apply('!!');

    expect(api.lastReferralCode, isNull);
    expect(said.single, contains('not valid'));
  });

  test('retryPending redeems a parked code and announces it', () async {
    store.code = 'ZANG-ABC123';
    api.referralResult = const ReferralResult(ok: true);

    await invite.retryPending();

    expect(api.lastReferralCode, 'ZANGABC123');
    expect(store.code, isNull);
    expect(said.single, contains('25%'));
  });

  test('retryPending is silent while it still cannot reach the server', () async {
    store.code = 'ZANG-ABC123';
    api.referralResult = null;

    await invite.retryPending();

    expect(store.code, 'ZANGABC123');
    expect(said, isEmpty);
  });

  test('retryPending does nothing when no code is parked', () async {
    api.referralResult = const ReferralResult(ok: true);

    await invite.retryPending();

    expect(api.lastReferralCode, isNull);
    expect(said, isEmpty);
  });
}
