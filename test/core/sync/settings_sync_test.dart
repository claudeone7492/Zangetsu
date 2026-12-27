import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:watch_app/core/sync/cross_device_sync.dart';
import 'package:watch_app/core/sync/sync_kind.dart';
import 'package:watch_app/core/sync/sync_sources.dart';
import 'package:watch_app/core/playback/resume_store.dart';

class _Cloud implements SyncTransport {
  Map<String, dynamic>? payload;
  int uploads = 0;
  bool down = false;

  @override
  Future<Map<String, dynamic>?> download(String userId) async {
    if (down) throw StateError('offline');
    return payload;
  }

  @override
  Future<void> upload(String userId, Map<String, dynamic> payload) async {
    if (down) throw StateError('offline');
    uploads++;
    this.payload = payload;
  }

  Map<String, Object?> settings() {
    final bundles = payload?['bundles'] as Map?;
    final s = bundles?['settings'] as Map?;
    return Map<String, Object?>.from((s?['entries'] as Map?) ?? const {});
  }
}

void main() {
  late Directory dir;
  late Box<String> prefs;
  late ResumeStore resume;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('settings_sync_test');
    Hive.init(dir.path);
    prefs = await Hive.openBox<String>('ui_prefs');
    await Hive.openBox<String>(SyncBaseStore.boxName);
    await Hive.openBox<Map>(ResumeStore.boxName);
    resume = ResumeStore();
  });

  tearDown(() async {
    await Hive.deleteFromDisk();
    await Hive.close();
    await dir.delete(recursive: true);
  });

  Future<SyncReport> sync(_Cloud cloud) => CrossDeviceSync(
    resume: resume,
    transport: cloud,
    userId: () => 'user-1',
    kinds: [settingsKind()],
  ).sync();

  test(
    'a phone that has never touched a setting adopts the account copy',
    () async {
      final cloud = _Cloud()
        ..payload = {
          'bundles': {
            'settings': {
              'entries': {'ui_prefs::sort': 'title', 'ui_prefs::grid': '4'},
            },
          },
        };

      final report = await sync(cloud);

      expect(report.failed, isFalse);
      expect(prefs.get('sort'), 'title');
      expect(prefs.get('grid'), '4');
      expect(report.byKind['settings'], 2);
    },
  );

  test('a setting changed here is pushed, and the account keeps it', () async {
    prefs.put('sort', 'recent');
    final cloud = _Cloud()
      ..payload = {
        'bundles': {
          'settings': {
            'entries': {'ui_prefs::grid': '3'},
          },
        },
      };

    final report = await sync(cloud);

    expect(prefs.get('grid'), '3', reason: 'the untouched key came down');
    expect(cloud.settings()['ui_prefs::sort'], 'recent');
    expect(cloud.settings()['ui_prefs::grid'], '3');
    expect(report.pushed, 1);
    expect(report.pulled, 1);
  });

  test('both sides changed the same key: this device keeps its own', () async {
    prefs.put('sort', 'recent');
    // The account already carries "title", but this device never saw that
    // value, so it is not a change this device should overwrite blindly.
    final cloud = _Cloud()
      ..payload = {
        'bundles': {
          'settings': {
            'entries': {'ui_prefs::sort': 'title'},
          },
        },
      };

    final report = await sync(cloud);

    expect(prefs.get('sort'), 'recent');
    expect(cloud.settings()['ui_prefs::sort'], 'recent');
    expect(report.merged, 1);
  });

  test('a setting removed here is removed there', () async {
    final cloud = _Cloud()
      ..payload = {
        'bundles': {
          'settings': {
            'entries': {'ui_prefs::sort': 'title'},
          },
        },
      };
    // Learn the account's value (and record the baseline), then drop it here.
    await sync(cloud);
    expect(prefs.get('sort'), 'title');
    await prefs.delete('sort');

    final second = await sync(cloud);

    expect(cloud.settings().containsKey('ui_prefs::sort'), isFalse);
    expect(second.byKind['settings'], 1);
  });

  test('a second sync with nothing changed writes nothing new', () async {
    prefs.put('sort', 'recent');
    final cloud = _Cloud();
    await sync(cloud);
    final uploadsAfterFirst = cloud.uploads;

    final report = await sync(cloud);

    expect(report.touched, 0);
    expect(cloud.uploads, uploadsAfterFirst + 1);
  });

  test('the library unions instead of replacing', () async {
    final mine = await Hive.openBox<Map>('my_list');
    await mine.put('mine::1', {
      'sourceId': 'mine',
      'id': '1',
      'title': 'Kept here',
    });
    final cloud = _Cloud()
      ..payload = {
        'bundles': {
          'library': {
            'entries': {
              'all': {
                'myList': [
                  {
                    'sourceId': 'theirs',
                    'id': '2',
                    'title': 'From the account',
                  },
                ],
              },
            },
          },
        },
      };
    final sync = CrossDeviceSync(
      resume: resume,
      transport: cloud,
      userId: () => 'user-1',
      kinds: [libraryKind()],
    );

    await sync.sync();

    expect(mine.get("mine::1"), isNotNull);
    expect(mine.get("theirs::2"), isNotNull);
    final sent =
        ((cloud.payload!['bundles'] as Map)['library'] as Map)['entries']
            as Map;
    final rows = ((sent['all'] as Map)['myList'] as List);
    expect(rows, hasLength(2));
  });

  test('offline leaves every setting alone', () async {
    prefs.put('sort', 'recent');
    final cloud = _Cloud()..down = true;

    final report = await sync(cloud);

    expect(report.failed, isTrue);
    expect(prefs.get('sort'), 'recent');
  });
}
