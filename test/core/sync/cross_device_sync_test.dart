import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:watch_app/core/playback/resume_store.dart';
import 'package:watch_app/core/sync/cross_device_sync.dart';

class _FakeTransport implements SyncTransport {
  _FakeTransport([this.payload]);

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

  Map<String, Object?> entries() {
    final bundles = payload?['bundles'] as Map?;
    final resume = bundles?['resume'] as Map?;
    return Map<String, Object?>.from((resume?['entries'] as Map?) ?? const {});
  }
}

void main() {
  late Directory dir;
  late ResumeStore store;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('sync_test');
    Hive.init(dir.path);
    await Hive.openBox<Map>(ResumeStore.boxName);
    store = ResumeStore();
  });

  tearDown(() async {
    await Hive.deleteFromDisk();
    await Hive.close();
    await dir.delete(recursive: true);
  });

  Future<void> mark(String episode, int seconds, {bool watched = false}) async {
    await store.save(
      'src',
      'show',
      episode,
      Duration(seconds: seconds),
      const Duration(minutes: 40),
    );
    if (watched) {
      await store.setWatched('src', 'show', episode, watched: true);
    }
  }

  test('a device with nothing pushes what it has', () async {
    await mark('S1E1', 300);
    final transport = _FakeTransport();

    final report = await CrossDeviceSync(
      resume: store,
      transport: transport,
      userId: () => 'user-1',
    ).sync();

    expect(report.failed, isFalse);
    expect(report.pushed, 1);
    expect(transport.uploads, 1);
    expect(transport.entries(), hasLength(1));
  });

  test('a further-along mark from the other device wins', () async {
    await mark('S1E1', 300);
    final key = store.snapshot().keys.single;
    final transport = _FakeTransport({
      'bundles': {
        'resume': {
          'entries': {
            key: {'positionMs': 900000, 'durationMs': 2400000},
          },
        },
        'library': {
          'items': ['kept'],
        },
      },
    });

    final report = await CrossDeviceSync(
      resume: store,
      transport: transport,
      userId: () => 'user-1',
    ).sync();

    expect(report.merged, 1);
    expect(store.snapshot()[key]!['positionMs'], 900000);
    // The bundle the backup screen owns is left exactly as it was.
    expect((transport.payload!['bundles'] as Map)['library'], {
      'items': ['kept'],
    });
  });

  test('a local mark the cloud has never seen is pushed, not overwritten', () {
    final merged = CrossDeviceSync.merge(
      {
        'k': {'positionMs': 100, 'durationMs': 200},
      },
      {
        'other': {'positionMs': 5, 'durationMs': 200},
      },
    );

    expect(merged.keys, containsAll(['k', 'other']));
    expect(merged['k']!['positionMs'], 100);
  });

  test('a hand-set watched flag survives a shorter resume point', () {
    final merged = CrossDeviceSync.merge(
      {
        'k': {'positionMs': 10, 'durationMs': 200, 'markedWatched': true},
      },
      {
        'k': {'positionMs': 190, 'durationMs': 200},
      },
    );

    expect(merged['k']!['markedWatched'], true);
    expect(merged['k']!['positionMs'], 190);
    expect(merged['k']!['durationMs'], 200);
  });

  test('being signed out or offline changes nothing', () async {
    await mark('S1E1', 300);
    final before = store.snapshot();

    final signedOut = await CrossDeviceSync(
      resume: store,
      transport: _FakeTransport(),
      userId: () => null,
    ).sync();
    expect(signedOut.failed, isTrue);

    final offline = await CrossDeviceSync(
      resume: store,
      transport: _FakeTransport()..down = true,
      userId: () => 'user-1',
    ).sync();
    expect(offline.failed, isTrue);
    expect(store.snapshot(), before);
  });

  test('a second run with both sides equal reports nothing to do', () async {
    await mark('S1E1', 300);
    final transport = _FakeTransport();
    final sync = CrossDeviceSync(
      resume: store,
      transport: transport,
      userId: () => 'user-1',
    );

    await sync.sync();
    final again = await sync.sync();

    expect(again.touched, 0);
  });
}
