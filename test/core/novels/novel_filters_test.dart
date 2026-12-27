import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:watch_app/core/hive/safe_box.dart';
import 'package:watch_app/core/novels/novel_filters.dart';

void main() {
  setUpAll(() async {
    final dir = await Directory.systemTemp.createTemp('novel_filters');
    hiveBoxDir = dir.path;
    Hive.init(dir.path);
  });

  tearDownAll(() async {
    await Hive.close();
  });

  const schema = <String, dynamic>{
    'sort': {
      'type': 'Picker',
      'label': 'Sort by',
      'value': 'popular',
      'options': [
        {'label': 'Popular', 'value': 'popular'},
        {'label': 'Newest', 'value': 'newest'},
      ],
    },
    'genre': {
      'type': 'Picker',
      'label': 'Genres',
      'value': <String>[],
      'options': [
        {'label': 'Action', 'value': '1'},
        {'label': 'Romance', 'value': '2'},
      ],
    },
    'syosetu': {'type': 'Switch', 'label': 'Syosetu only', 'value': false},
    'notAFilter': 'ignored',
  };

  test('a schema becomes labelled fields, in the plugin order', () {
    final fields = novelFilterFields(schema);

    expect(fields.map((f) => f.key), ['sort', 'genre', 'syosetu']);
    expect(fields.first.label, 'Sort by');
    expect(fields.first.options.map((o) => o.value), ['popular', 'newest']);
    expect(fields[1].isMulti, isTrue);
    expect(fields[2].isSwitch, isTrue);
  });

  test(
    'the payload carries a type and a value per key, as plugins read it',
    () {
      final fields = novelFilterFields(schema);

      final payload = novelFilterPayload(fields, const {});

      expect(payload['sort'], {'type': 'Picker', 'value': 'popular'});
      // An empty multi-pick is "no opinion" and is not sent at all.
      expect(payload.containsKey('genre'), isFalse);
      // A switch that is off is a real answer, so it is sent.
      expect(payload['syosetu'], {'type': 'Switch', 'value': false});
    },
  );

  test('what the user picked wins over the plugin default', () {
    final fields = novelFilterFields(schema);

    final payload = novelFilterPayload(fields, const {
      'sort': 'newest',
      'genre': ['1', '2'],
    });

    expect(payload['sort'], {'type': 'Picker', 'value': 'newest'});
    expect(payload['genre'], {
      'type': 'Picker',
      'value': ['1', '2'],
    });
  });

  test('a pick is remembered per source and cleared when emptied', () async {
    await NovelFilterStore.setFor('lnr:a', const {'sort': 'newest'});
    await NovelFilterStore.setFor('lnr:b', const {
      'genre': ['1'],
    });

    expect(NovelFilterStore.valuesFor('lnr:a'), {'sort': 'newest'});
    expect(NovelFilterStore.anySet('lnr:a'), isTrue);
    expect(NovelFilterStore.valuesFor('lnr:c'), isEmpty);
    expect(NovelFilterStore.anySet('lnr:c'), isFalse);

    await NovelFilterStore.setFor('lnr:a', const {'sort': ''});

    expect(NovelFilterStore.valuesFor('lnr:a'), isEmpty);
    expect(NovelFilterStore.anySet('lnr:a'), isFalse);
  });

  test('a saved pick survives a reload', () async {
    await NovelFilterStore.setFor('lnr:keep', const {'sort': 'newest'});
    await NovelFilterStore.load();

    expect(NovelFilterStore.valuesFor('lnr:keep'), {'sort': 'newest'});
  });
}
