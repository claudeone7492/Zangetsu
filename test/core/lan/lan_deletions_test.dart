import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:watch_app/core/lan/lan_payload.dart';
import 'package:watch_app/core/lan/lan_prefs.dart';
import 'package:watch_app/core/playback/resume_store.dart';

/// Payloads as they arrive from another device — literal maps, not app objects.
Map<String, dynamic> wire({
  Map<String, Object?> positions = const {},
  Map<String, Object?> deleted = const {},
  Map<String, Object?> settings = const {},
  Map<String, Object?>? library,
  bool withResume = true,
  bool withSettings = true,
  bool withLibrary = true,
}) => {
  'version': LanPayload.version,
  'bundles': {
    if (withResume) 'resume': {'entries': positions, 'deleted': deleted},
    if (withSettings) 'settings': {'entries': settings},
    if (withLibrary && library != null)
      'library': {
        'entries': {'all': library},
      },
  },
};

void main() {
  late Directory dir;

  setUpAll(() async {
    dir = await Directory.systemTemp.createTemp('lan_delete');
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
    if (!Hive.isBoxOpen(ResumeStore.deletedBoxName)) {
      await Hive.openBox<Map>(ResumeStore.deletedBoxName);
    }
    if (!Hive.isBoxOpen('ui_prefs')) await Hive.openBox<String>('ui_prefs');
    if (!Hive.isBoxOpen('my_list')) await Hive.openBox<Map>('my_list');
    if (!Hive.isBoxOpen(LanPrefs.boxName)) {
      await Hive.openBox<dynamic>(LanPrefs.boxName);
    }
    await Hive.box<Map>(ResumeStore.boxName).clear();
    await Hive.box<Map>(ResumeStore.deletedBoxName).clear();
    await Hive.box<String>('ui_prefs').clear();
    await Hive.box<Map>('my_list').clear();
    await Hive.box<dynamic>(LanPrefs.boxName).clear();
  });

  LanPayload payload() => LanPayload(resume: ResumeStore());

  test('a mark removed on the other device is removed here', () async {
    final store = ResumeStore();
    await store.save(
      'src',
      'show',
      'S1E1',
      const Duration(minutes: 5),
      const Duration(minutes: 45),
    );

    // The other device deleted it a minute ago and says so.
    await payload().apply(
      wire(
        positions: {
          'src::show::S1E1': {'positionMs': 300000, 'durationMs': 2700000},
        },
        // Newer than the mark above: deleted after it was written.
        deleted: {
          'src::show::S1E1': DateTime.now().millisecondsSinceEpoch + 60000,
        },
      ),
    );

    expect(store.get('src', 'show', 'S1E1'), isNull);
  });

  test('a mark deleted here is not handed back by the other device', () async {
    final store = ResumeStore();
    await store.save(
      'src',
      'show',
      'S1E2',
      const Duration(minutes: 5),
      const Duration(minutes: 45),
    );
    await store.setWatched('src', 'show', 'S1E2', watched: false);
    expect(store.get('src', 'show', 'S1E2'), isNull);

    // The other device still has the old mark and knows nothing of the delete.
    await payload().apply(
      wire(
        positions: {
          'src::show::S1E2': {'positionMs': 300000, 'durationMs': 2700000},
        },
      ),
    );

    expect(store.get('src', 'show', 'S1E2'), isNull);
    // ...and the deletion is offered back, so the other device learns of it.
    expect(
      payload().snapshot()['bundles']['resume']['deleted'],
      contains('src::show::S1E2'),
    );
  });

  test('watching again is the un-delete', () async {
    final store = ResumeStore();
    await store.save(
      'src',
      'show',
      'S1E3',
      const Duration(minutes: 5),
      const Duration(minutes: 45),
    );
    await store.setWatched('src', 'show', 'S1E3', watched: false);
    await store.save(
      'src',
      'show',
      'S1E3',
      const Duration(minutes: 8),
      const Duration(minutes: 45),
    );

    expect(store.deletedSnapshot(), isEmpty);
    await payload().apply(
      wire(
        deleted: {
          'src::show::S1E3': DateTime.now().millisecondsSinceEpoch - 60000,
        },
      ),
    );
    // Written after that deletion, so it survives it: only a delete newer than
    // the mark takes the mark away.
    expect(
      store.get('src', 'show', 'S1E3')?.position,
      const Duration(minutes: 8),
    );
  });

  test('library is neither sent nor taken when its switch is off', () async {
    await LanPrefs.setLibrary(false);
    await payload().apply(
      wire(
        library: {
          'items': [
            {'id': 'tt1', 'title': 'A film'},
          ],
        },
      ),
    );

    final snapshot = payload().snapshot();
    expect(snapshot['bundles'].containsKey('library'), isFalse);
    expect(Hive.box<Map>('my_list').isEmpty, isTrue);

    await LanPrefs.setLibrary(true);
    expect(payload().snapshot()['bundles'].containsKey('library'), isTrue);
  });

  test('positions switched off means positions do not travel', () async {
    await LanPrefs.setPositions(false);
    await ResumeStore().save(
      'src',
      'show',
      'S1E4',
      const Duration(minutes: 5),
      const Duration(minutes: 45),
    );

    expect(payload().snapshot()['bundles'].containsKey('resume'), isFalse);

    await payload().apply(
      wire(
        positions: {
          'src::show::S1E5': {'positionMs': 1000, 'durationMs': 2000},
        },
      ),
    );
    expect(ResumeStore().get('src', 'show', 'S1E5'), isNull);
  });
}
