import 'package:flutter_test/flutter_test.dart';
import 'package:watch_app/core/subscription/subscription_models.dart';

void main() {
  test('parses device binding conflict flags', () {
    final identity = DeviceIdentity.fromMap({
      'session_id': '00000000-0000-0000-0000-000000000001',
      'is_new': false,
      'entitled': false,
      'show_paywall': true,
      'device_mismatch': true,
      'concurrent_installs': true,
      'network_mismatch': true,
      'install_count': 2,
    });

    expect(identity, isNotNull);
    expect(identity!.deviceMismatch, isTrue);
    expect(identity.concurrentInstalls, isTrue);
    expect(identity.networkMismatch, isTrue);
    expect(identity.installCount, 2);
    expect(identity.hasDeviceConflict, isTrue);
  });

  test('round-trips conflict flags through the offline cache', () {
    const identity = DeviceIdentity(
      sessionId: '00000000-0000-0000-0000-000000000001',
      isNew: false,
      networkMismatch: true,
      installCount: 3,
    );

    final restored = DeviceIdentity.fromMap(identity.toMap());

    expect(restored, isNotNull);
    expect(restored!.networkMismatch, isTrue);
    expect(restored.installCount, 3);
    expect(restored.hasDeviceConflict, isTrue);
  });
}
