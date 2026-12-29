// A device the beacon cannot reach is still a device: it can be typed in, it
// is remembered, and the bubble hands a screen a roster with proof of life.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:watch_app/core/lan/lan_bubble.dart';
import 'package:watch_app/core/lan/lan_payload.dart';
import 'package:watch_app/core/lan/lan_prefs.dart';
import 'package:watch_app/core/lan/lan_sync.dart';
import 'package:watch_app/core/playback/resume_store.dart';

void main() {
  group('reading an address', () {
    test('host:port is taken as it is', () {
      final u = LanSync.parseEndpoint('192.168.1.20:46080');
      expect(u, isNotNull);
      expect(u!.host, '192.168.1.20');
      expect(u.port, 46080);
    });

    test('a scheme is optional, and http is the one that works', () {
      expect(LanSync.parseEndpoint('http://tv.local:46080')!.host, 'tv.local');
      expect(LanSync.parseEndpoint('https://tv.local:46080'), isNull);
    });

    test('a bare host takes the bubble port', () {
      expect(LanSync.parseEndpoint('tv.local')!.port, LanBubble.defaultPort);
    });

    test('what is not an address is refused', () {
      for (final bad in ['', '   ', 'http://', 'not a host at all:']) {
        expect(LanSync.parseEndpoint(bad), isNull, reason: bad);
      }
      expect(LanSync.parseEndpoint('host:80'), isNull);
    });
  });

  group('devices added by hand', () {
    late Directory dir;

    setUpAll(() async {
      dir = await Directory.systemTemp.createTemp('lan-devices');
      Hive.init(dir.path);
    });

    tearDownAll(() async {
      await Hive.close();
      if (dir.existsSync()) await dir.delete(recursive: true);
    });

    setUp(() async {
      if (Hive.isBoxOpen(LanPrefs.boxName)) {
        await Hive.box(LanPrefs.boxName).clear();
      } else {
        await Hive.openBox(LanPrefs.boxName);
      }
      if (!Hive.isBoxOpen(ResumeStore.boxName)) {
        await Hive.openBox<Map>(ResumeStore.boxName);
      }
      if (!Hive.isBoxOpen('ui_prefs')) await Hive.openBox<String>('ui_prefs');
      if (!Hive.isBoxOpen('my_list')) await Hive.openBox<Map>('my_list');
    });

    test('an added device survives a restart, once', () async {
      expect(LanPrefs.manualPeers, isEmpty);
      await LanPrefs.addManualPeer('192.168.1.20:46080');
      await LanPrefs.addManualPeer('192.168.1.20:46080');
      await LanPrefs.addManualPeer('192.168.1.21:46080');
      expect(LanPrefs.manualPeers, [
        '192.168.1.20:46080',
        '192.168.1.21:46080',
      ]);

      await LanPrefs.removeManualPeer('192.168.1.20:46080');
      expect(LanPrefs.manualPeers, ['192.168.1.21:46080']);
    });

    test('the roster says who is there, and forgets a manual device', () async {
      final bubble = LanBubble(
        accountId: 'user-1',
        payload: LanPayload(resume: ResumeStore()),
        deviceId: 'phone',
        port: 0,
        announce: false,
      );
      await bubble.start();
      addTearDown(bubble.stop);

      expect(bubble.state.value.devices, isEmpty);

      bubble.addPeer(
        Uri.parse('http://127.0.0.1:46080'),
        id: 'tv',
        name: 'TV',
        manual: true,
      );
      final device = bubble.state.value.devices.single;
      expect(device.name, 'TV');
      expect(device.endpoint, '127.0.0.1:46080');
      expect(device.manual, isTrue);
      expect(device.online, isTrue);
      expect(bubble.state.value.peers, 1);

      bubble.removePeer('tv');
      expect(bubble.state.value.devices, isEmpty);
      expect(bubble.state.value.peers, 0);
    });
  });
}
