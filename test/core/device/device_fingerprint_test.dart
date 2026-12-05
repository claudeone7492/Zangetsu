import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:watch_app/core/device/device_fingerprint.dart';

/// The fingerprint is the app's account: subscriptions, promos and trials are
/// keyed on it server-side. These tests pin the property that makes a
/// reinstall keep its subscription — the same device must produce the same
/// fingerprint with no app data on disk.
void main() {
  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('device_fingerprint_test');
    Hive.init(tempDir.path);
    DeviceFingerprint.debugReset();
    DeviceFingerprint.debugSignals = () async => const DeviceSignals(
      'Android 15',
      'Google Pixel 8',
      stableId: 'android-id-123',
    );
  });

  tearDown(() async {
    DeviceFingerprint.debugSignals = null;
    DeviceFingerprint.debugReset();
    await Hive.close();
    await tempDir.delete(recursive: true);
  });

  /// Uninstall: every box file goes, so the salt and the cached fingerprint
  /// with it.
  Future<void> reinstall() async {
    await Hive.deleteBoxFromDisk('device_identity');
    DeviceFingerprint.debugReset();
  }

  test('a reinstall on the same device keeps its fingerprint', () async {
    final first = await DeviceFingerprint.value();

    await reinstall();

    expect(await DeviceFingerprint.value(), first);
  });

  test('an OS or model change does not move the identity', () async {
    final first = await DeviceFingerprint.value();

    await reinstall();
    DeviceFingerprint.debugSignals = () async => const DeviceSignals(
      'Android 16',
      'Google Pixel 8 Pro',
      stableId: 'android-id-123',
    );

    // A device that updates and then reinstalls must still land on its
    // subscription row.
    expect(await DeviceFingerprint.value(), first);
  });

  test('two devices never share an identity', () async {
    final first = await DeviceFingerprint.value();

    await reinstall();
    DeviceFingerprint.debugSignals = () async => const DeviceSignals(
      'Android 15',
      'Google Pixel 8',
      stableId: 'android-id-999',
    );

    expect(await DeviceFingerprint.value(), isNot(first));
  });

  test('a restored fingerprint cannot outrank the current device id', () async {
    final first = await DeviceFingerprint.value();

    // A backup from another phone restores the old box, but this phone's
    // stable id is different. The restored value must not win.
    DeviceFingerprint.debugReset();
    DeviceFingerprint.debugSignals = () async => const DeviceSignals(
      'Android 15',
      'Google Pixel 8',
      stableId: 'android-id-999',
    );

    expect(await DeviceFingerprint.value(), isNot(first));
  });

  test('a restored box on the same device keeps its fingerprint', () async {
    final first = await DeviceFingerprint.value();

    // Same stable id and the box is still present: no unnecessary rotation.
    DeviceFingerprint.debugReset();

    expect(await DeviceFingerprint.value(), first);
  });

  test('the stored fingerprint is rewritten after a device change', () async {
    await DeviceFingerprint.value();

    DeviceFingerprint.debugReset();
    DeviceFingerprint.debugSignals = () async => const DeviceSignals(
      'Android 15',
      'Google Pixel 8',
      stableId: 'android-id-999',
    );
    final second = await DeviceFingerprint.value();

    // A later launch on the same new device must return the new identity, not
    // the stale value the restore left behind.
    DeviceFingerprint.debugReset();
    expect(await DeviceFingerprint.value(), second);
  });

  test('stableIdHash is stable and differs across devices', () async {
    final first = await DeviceFingerprint.stableIdHash();

    DeviceFingerprint.debugReset();
    expect(await DeviceFingerprint.stableIdHash(), first);

    DeviceFingerprint.debugReset();
    DeviceFingerprint.debugSignals = () async => const DeviceSignals(
      'Android 15',
      'Google Pixel 8',
      stableId: 'android-id-999',
    );
    expect(await DeviceFingerprint.stableIdHash(), isNot(first));
  });

  test('stableIdHash is null without a stable id', () async {
    DeviceFingerprint.debugSignals = () async =>
        const DeviceSignals('Linux', 'PC');

    expect(await DeviceFingerprint.stableIdHash(), isNull);
  });

  test(
    'installId is stable within an install and changes on reinstall',
    () async {
      final first = await DeviceFingerprint.installId();

      expect(first.length, greaterThanOrEqualTo(16));
      expect(await DeviceFingerprint.installId(), first);

      await reinstall();

      expect(await DeviceFingerprint.installId(), isNot(first));
    },
  );

  test('networkHash is null or a sha256 digest', () async {
    final hash = await DeviceFingerprint.networkHash();

    if (hash != null) expect(hash.length, 64);
  });

  test('a mobile device with no stable id fails closed', () async {
    DeviceFingerprint.debugSignals = () async =>
        const DeviceSignals('Android 15', 'Google Pixel 8');

    // A per-install salt would reset the identity (and promo/referral use) on
    // clear-data, so mobile must refuse rather than hand out a new device.
    await expectLater(DeviceFingerprint.value(), throwsStateError);
  });

  test(
    'a platform with no stable id falls back to a per-install salt',
    () async {
      DeviceFingerprint.debugSignals = () async =>
          const DeviceSignals('Linux', 'PC');

      final first = await DeviceFingerprint.value();

      await reinstall();

      // Nothing survives the uninstall on such a platform, which is the old
      // behaviour rather than a regression.
      expect(await DeviceFingerprint.value(), isNot(first));
    },
  );
}
