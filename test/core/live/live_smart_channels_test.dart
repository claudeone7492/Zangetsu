import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:watch_app/core/live/live_smart_channels.dart';
import 'package:watch_app/core/models/media_item.dart';
import 'package:watch_app/core/models/provider_info.dart';

MediaItem channel(String title, {String? url}) => MediaItem(
  id: title,
  title: title,
  url: url ?? 'http://stream.test/$title',
  type: ProviderType.movie,
  sourceId: 'liveplaylist',
);

void main() {
  late Directory dir;

  setUpAll(() async {
    dir = await Directory.systemTemp.createTemp('smart');
    Hive.init(dir.path);
  });

  tearDownAll(() async {
    await Hive.close();
    if (dir.existsSync()) await dir.delete(recursive: true);
  });

  setUp(() async {
    if (!Hive.isBoxOpen(LiveSmartChannels.boxName)) {
      await Hive.openBox<dynamic>(LiveSmartChannels.boxName);
    }
    await Hive.box<dynamic>(LiveSmartChannels.boxName).clear();
    await LiveSmartChannels.load();
  });

  test('a keyword matches anywhere in the name, whatever the case', () {
    const rule = SmartChannelRule(
      id: '1',
      label: 'Football',
      keywords: ['bein sports', 'sky sports'],
    );
    expect(rule.matches('beIN SPORTS 2 AR HD'), isTrue);
    expect(rule.matches('Sky Sports Main Event'), isTrue);
    expect(rule.matches('BBC News'), isFalse);
  });

  test('extra spaces in a name do not hide a match', () {
    const rule = SmartChannelRule(
      id: '1',
      label: 'Kids',
      keywords: ['cartoon network'],
    );
    expect(rule.matches('Cartoon   Network  HD'), isTrue);
  });

  test('a rule gathers channels from every playlist, once each', () {
    const rule = SmartChannelRule(id: '1', label: 'News', keywords: ['news']);
    final channels = [
      channel('BBC News'),
      channel('CNN News', url: 'http://other.test/cnn'),
      channel('BBC News', url: 'http://mirror.test/bbc'),
      channel('Cartoon Network'),
    ];

    final rail = LiveSmartChannels.filter(channels, rule);

    expect(rail.map((c) => c.title), ['BBC News', 'CNN News', 'BBC News']);
    // The second BBC News is a different stream, so it is kept; an exact
    // repeat of the same URL is not.
    expect(
      LiveSmartChannels.filter([...channels, channel('BBC News')], rule).length,
      3,
    );
  });

  test('rules are saved, listed in label order, and removed', () async {
    await LiveSmartChannels.add('Football', 'bein sports, sky sports');
    await LiveSmartChannels.add('Anime', 'crunchyroll, toonami');

    expect(LiveSmartChannels.rules.value.map((r) => r.label), [
      'Anime',
      'Football',
    ]);

    final football = LiveSmartChannels.rules.value.last;
    expect(football.keywords, ['bein sports', 'sky sports']);

    await LiveSmartChannels.remove(football.id);
    expect(LiveSmartChannels.rules.value.map((r) => r.label), ['Anime']);
  });

  test(
    'a rule written by an older build with no keywords is skipped',
    () async {
      await Hive.box<dynamic>(LiveSmartChannels.boxName).put('bad', {
        'id': 'bad',
        'label': 'Empty',
        'keywords': const <String>[],
      });
      await LiveSmartChannels.load();
      expect(LiveSmartChannels.rules.value, isEmpty);
    },
  );

  test('a rule survives JSON, so a backup can carry it', () {
    const rule = SmartChannelRule(
      id: '7',
      label: 'Kids',
      keywords: ['nick', 'cartoon network'],
    );
    final copy = SmartChannelRule.fromMap(rule.toMap());
    expect(copy, rule);
  });
}
