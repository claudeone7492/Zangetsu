import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:watch_app/core/lan/lan_bubble.dart';
import 'package:watch_app/core/lan/lan_payload.dart';
import 'package:watch_app/core/playback/resume_store.dart';

/// A payload as it would arrive from another device, built from literal JSON —
/// what actually crosses the wire.
Map<String, dynamic> wire({
  Map<String, Object?> positions = const {},
  Map<String, Object?> settings = const {},
  Map<String, Object?>? library,
}) => {
  'version': LanPayload.version,
  'bundles': {
    'resume': {'entries': positions},
    'settings': {'entries': settings},
    if (library != null)
      'library': {
        'entries': {'all': library},
      },
  },
};

void main() {
  late Directory dir;

  setUpAll(() async {
    dir = await Directory.systemTemp.createTemp('lan');
    Hive.init(dir.path);
  });

  tearDownAll(() async {
    await Hive.close();
    if (dir.existsSync()) await dir.delete(recursive: true);
  });

  setUp(() async {
    if (!Hive.isBoxOpen(ResumeStore.boxName)) {
      await Hive.openBox<Map>(ResumeStore.boxName);
    }
    if (!Hive.isBoxOpen('ui_prefs')) await Hive.openBox<String>('ui_prefs');
    if (!Hive.isBoxOpen('my_list')) await Hive.openBox<Map>('my_list');
    await Hive.box<Map>(ResumeStore.boxName).clear();
    await Hive.box<String>('ui_prefs').clear();
    await Hive.box<Map>('my_list').clear();
  });

  LanPayload payload() => LanPayload(resume: ResumeStore());

  test('positions meet at whichever mark is further along', () async {
    final p = payload();
    await ResumeStore().save(
      'src',
      'show',
      'S1E1',
      const Duration(minutes: 5),
      const Duration(minutes: 40),
    );

    final merged = await p.apply(
      wire(
        positions: {
          'src::show::S1E1': {'positionMs': 1200000, 'durationMs': 2400000},
        },
      ),
    );

    expect(ResumeStore().snapshot().values.single['positionMs'], 1200000);
    expect(
      merged['bundles']['resume']['entries']['src::show::S1E1']['positionMs'],
      1200000,
    );
  });

  test('a shorter mark from the other device does not pull you back', () async {
    final p = payload();
    await ResumeStore().save(
      'src',
      'show',
      'S1E1',
      const Duration(minutes: 20),
      const Duration(minutes: 40),
    );

    await p.apply(
      wire(
        positions: {
          'src::show::S1E1': {'positionMs': 180000, 'durationMs': 2400000},
        },
      ),
    );

    expect(ResumeStore().snapshot().values.single['positionMs'], 1200000);
  });

  test('a preference this device never set is taken from the other', () async {
    await payload().apply(wire(settings: {'ui_prefs::sort': 'title'}));

    expect(Hive.box<String>('ui_prefs').get('sort'), 'title');
  });

  test('a preference both devices set is not overwritten', () async {
    await Hive.box<String>('ui_prefs').put('sort', 'recent');

    final merged = await payload().apply(
      wire(settings: {'ui_prefs::sort': 'title'}),
    );

    expect(Hive.box<String>('ui_prefs').get('sort'), 'recent');
    expect(
      merged['bundles']['settings']['entries']['ui_prefs::sort'],
      'recent',
      reason: 'the answer carries this device value, not the one it refused',
    );
  });

  test('a payload with no bundles changes nothing', () async {
    await ResumeStore().save(
      'src',
      'show',
      'S1E1',
      const Duration(minutes: 20),
      const Duration(minutes: 40),
    );

    final merged = await payload().apply({'nothing': 'useful'});

    expect(ResumeStore().snapshot(), hasLength(1));
    expect(merged['bundles'], isNotNull);
  });

  test('an empty payload is not mistaken for an empty library', () async {
    await Hive.box<Map>(
      'my_list',
    ).put('theirs::2', {'sourceId': 'theirs', 'id': '2'});

    await payload().apply(wire());

    expect(Hive.box<Map>('my_list').length, 1);
  });

  group('over the Wi-Fi', () {
    late LanBubble a;
    late LanBubble lastB;

    Future<void> start({String bAccount = 'user-1'}) async {
      a = LanBubble(
        accountId: 'user-1',
        payload: payload(),
        deviceId: 'phone',
        port: 0,
        announce: false,
      );
      await a.start();
      addTearDown(a.stop);
      final b = LanBubble(
        accountId: bAccount,
        payload: payload(),
        deviceId: 'tv',
        port: 0,
        announce: false,
      );
      await b.start();
      addTearDown(b.stop);
      b.addPeer(
        Uri.parse('http://127.0.0.1:${a.state.value.port}'),
        id: 'phone',
        name: 'Phone',
      );
      expect(b.peers, hasLength(1));
      lastB = b;
    }

    test('a tick reaches the other device and comes back', () async {
      await start();

      await lastB.syncNow();

      expect(lastB.state.value.synced, isNotNull);
      expect(a.state.value.synced, isNotNull);
    });

    test('a device that does not know the account is refused', () async {
      await start(bAccount: 'someone-else');

      await lastB.syncNow();

      expect(lastB.state.value.synced, isNull);
      expect(a.state.value.synced, isNull);
    });

    test('no peers is not a reason to do anything', () async {
      final lonely = LanBubble(
        accountId: 'user-1',
        payload: payload(),
        deviceId: 'lonely',
        port: 0,
        announce: false,
      );
      await lonely.start();
      addTearDown(lonely.stop);

      await lonely.syncNow();

      expect(lonely.state.value.running, isTrue);
      expect(lonely.state.value.peers, 0);
      expect(lonely.state.value.synced, isNull);
    });
  });

  test('the beacon carries a hash of the account, never the account', () {
    LanBubble of(String account) => LanBubble(
      accountId: account,
      payload: payload(),
      deviceId: 'd',
      announce: false,
    );

    expect(of('user-1').group, isNot(contains('user-1')));
    expect(
      of('user-1').group,
      of('user-1').group,
      reason: 'two devices of one account must find each other',
    );
    expect(of('user-2').group, isNot(of('user-1').group));
    expect(of('user-1').key, isNot(contains('user-1')));
  });

  test('a payload survives JSON, so what is signed is what is sent', () {
    final decoded = Map<String, dynamic>.from(
      jsonDecode(jsonEncode(payload().snapshot())) as Map,
    );

    expect(decoded['bundles'].keys, containsAll(['resume', 'settings']));
  });
}
