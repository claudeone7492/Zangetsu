import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:watch_app/core/subscription/subscription_models.dart';
import 'package:watch_app/core/subscription/trial_countdown.dart';
import 'package:watch_app/features/paywall/trial_countdown_badge.dart';

void main() {
  final controller = TrialCountdownController.instance;

  setUp(controller.debugReset);
  tearDown(controller.debugReset);

  DeviceIdentity identity({
    required bool isTrial,
    required bool entitled,
    DateTime? end,
    DateTime? serverNow,
  }) => DeviceIdentity(
    sessionId: 's1',
    isNew: false,
    trialUsed: isTrial,
    status: entitled ? 'active' : 'inactive',
    periodEnd: end,
    entitled: entitled,
    showPaywall: !entitled,
    isTrial: isTrial,
    serverNow: serverNow,
  );

  test('shows a countdown for an active trial', () {
    final now = DateTime.now().toUtc();
    controller.update(
      identity(
        isTrial: true,
        entitled: true,
        end: now.add(const Duration(hours: 2)),
        serverNow: now,
      ),
    );

    final value = controller.countdown.value;
    expect(value, isNotNull);
    expect(
      value!.remaining,
      greaterThan(const Duration(hours: 1, minutes: 59)),
    );
    expect(value.compactLabel, anyOf('2h 0m', '1h 59m'));
  });

  test('never shows a countdown for a paid subscription', () {
    final now = DateTime.now().toUtc();
    controller.update(
      identity(
        isTrial: false,
        entitled: true,
        end: now.add(const Duration(days: 20)),
        serverNow: now,
      ),
    );

    expect(controller.countdown.value, isNull);
    expect(controller.expired.value, isFalse);
  });

  test('an ended trial clears the badge and signals expiry', () {
    final now = DateTime.now().toUtc();
    controller.update(
      identity(
        isTrial: true,
        entitled: true,
        end: now.subtract(const Duration(seconds: 1)),
        serverNow: now,
      ),
    );

    expect(controller.countdown.value, isNull);
    expect(controller.expired.value, isTrue);
  });

  test('the cached identity keeps the trial flag and server clock', () {
    final now = DateTime.utc(2026, 11, 23, 8, 30);
    final original = identity(
      isTrial: true,
      entitled: true,
      end: now.add(const Duration(days: 2)),
      serverNow: now,
    );

    final cached = DeviceIdentity.fromMap(original.toMap());

    expect(cached, isNotNull);
    expect(cached!.isTrial, isTrue);
    expect(cached.serverNow, now);
  });

  test('compact labels cover days, hours and seconds', () {
    final end = DateTime.now();
    expect(
      TrialCountdown(
        endsAt: end,
        remaining: const Duration(days: 13, hours: 4),
      ).compactLabel,
      '13d 4h',
    );
    expect(
      TrialCountdown(
        endsAt: end,
        remaining: const Duration(hours: 4, minutes: 12),
      ).compactLabel,
      '4h 12m',
    );
    expect(
      TrialCountdown(
        endsAt: end,
        remaining: const Duration(minutes: 12, seconds: 8),
      ).compactLabel,
      '12m 08s',
    );
  });

  testWidgets('the badge is a small glass pill and disappears for paid', (
    t,
  ) async {
    final now = DateTime.now().toUtc();
    controller.update(
      identity(
        isTrial: true,
        entitled: true,
        end: now.add(const Duration(hours: 2)),
        serverNow: now,
      ),
    );

    await t.pumpWidget(
      const MaterialApp(home: Scaffold(body: TrialCountdownBadge())),
    );
    expect(find.byKey(const ValueKey('trial-countdown-badge')), findsOneWidget);
    expect(find.text('Free trial'), findsOneWidget);

    controller.update(
      identity(
        isTrial: false,
        entitled: true,
        end: now.add(const Duration(days: 20)),
        serverNow: now,
      ),
    );
    await t.pump();
    expect(find.byKey(const ValueKey('trial-countdown-badge')), findsNothing);
  });

  testWidgets('a live identify_device payload lights the pill', (t) async {
    final now = DateTime.now().toUtc();
    // Keys and values copied from a real identify_device response for a
    // device that had just started the trial. A field renamed on either side
    // breaks this test instead of silently dropping the pill in the field.
    final trialing = DeviceIdentity.fromMap({
      'session_id': '9ec78dbd-80b0-4061-bdb2-b6fe807b0eec',
      'is_new': false,
      'trial_used': true,
      'plan_key': 'stream_standard',
      'status': 'active',
      'period_end': now.add(const Duration(days: 14)).toIso8601String(),
      'entitled': true,
      'show_paywall': false,
      'trial_available': false,
      'days_left': 14,
      'is_trial': true,
      'server_now': now.toIso8601String(),
      'device_mismatch': false,
      'concurrent_installs': false,
      'network_mismatch': false,
      'install_count': 1,
    });

    expect(trialing, isNotNull);
    expect(trialing!.isTrial, isTrue);
    controller.update(trialing);

    await t.pumpWidget(
      const MaterialApp(home: Scaffold(body: TrialCountdownBadge())),
    );
    expect(find.byKey(const ValueKey('trial-countdown-badge')), findsOneWidget);
    expect(find.text('Free trial'), findsOneWidget);

    controller.update(null);
    await t.pump();
  });
}
