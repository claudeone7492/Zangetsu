import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:watch_app/core/models/media_item.dart';
import 'package:watch_app/core/models/provider_info.dart';
import 'package:watch_app/core/novels/novel_search.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  MediaItem novel(String title, String source, {String? cover}) => MediaItem(
    id: '$source:$title',
    title: title,
    cover: cover,
    url: '$source:$title',
    sourceId: source,
    type: ProviderType.novel,
  );

  group('one card per title', () {
    test('a book on three sites is one entry with three sources', () {
      final hits = mergeNovelHits([
        novel('The Beginning After the End', 'lnr:a'),
        novel('The Beginning After the End', 'lnr:b'),
        novel('the beginning after the end', 'lnr:c'),
      ]);

      expect(hits, hasLength(1));
      expect(hits.single.sources, ['lnr:a', 'lnr:b', 'lnr:c']);
      expect(hits.single.several, isTrue);
      // The first listing keeps the card, so the tab does not reshuffle.
      expect(hits.single.item.sourceId, 'lnr:a');
    });

    test('punctuation and spacing are not a difference', () {
      final hits = mergeNovelHits([
        novel('Re:Zero — Starting Life', 'lnr:a'),
        novel('Re Zero: Starting Life', 'lnr:b'),
      ]);

      expect(hits.single.sources, hasLength(2));
    });

    test('two different books stay two cards, in the order they came', () {
      final hits = mergeNovelHits([
        novel('Shadow Slave', 'lnr:a'),
        novel('Solo Leveling', 'lnr:a'),
      ]);

      expect(
        [for (final h in hits) h.item.title],
        ['Shadow Slave', 'Solo Leveling'],
      );
    });

    test('a card with no cover gives way to one that has a picture', () {
      final hits = mergeNovelHits([
        novel('Omniscient Reader', 'lnr:a'),
        novel('Omniscient Reader', 'lnr:b', cover: 'https://c/1.jpg'),
      ]);

      expect(hits.single.item.cover, 'https://c/1.jpg');
      expect(hits.single.sources, ['lnr:a', 'lnr:b']);
    });

    test('the same site answering twice is still one source', () {
      final hits = mergeNovelHits([
        novel('Lord of the Mysteries', 'lnr:a'),
        novel('Lord of the Mysteries', 'lnr:a'),
      ]);

      expect(hits.single.sources, ['lnr:a']);
      expect(hits.single.several, isFalse);
    });

    test('a title with no letters is never folded into the rest', () {
      final hits = mergeNovelHits([
        novel('***', 'lnr:a'),
        novel('***', 'lnr:b'),
        novel('Real Title', 'lnr:a'),
      ]);

      expect(hits, hasLength(3));
    });

    test('a title folds to letters and digits only', () {
      expect(
        novelKey('The Beginning: After the End!'),
        'beginning after the end',
      );
      expect(novelKey('  '), '');
    });
  });

  group('which sources a search asks', () {
    Future<void> fresh() async {
      await Hive.close();
      Hive.init((await Directory.systemTemp.createTemp('novel_prefs')).path);
      await Hive.openBox<dynamic>(NovelSearchPrefs.boxName);
      await NovelSearchPrefs.load();
      await NovelSearchPrefs.setMerge(false);
      for (final id in NovelSearchPrefs.hidden.toList()) {
        await NovelSearchPrefs.setAsks(id, true);
      }
    }

    test('every source is asked until one is turned off', () async {
      await fresh();
      expect(NovelSearchPrefs.asks('lnr:a'), isTrue);

      await NovelSearchPrefs.setAsks('lnr:a', false);

      expect(NovelSearchPrefs.asks('lnr:a'), isFalse);
      expect(NovelSearchPrefs.asks('lnr:b'), isTrue);
    });

    test('turning a source back on is enough to ask it again', () async {
      await fresh();
      await NovelSearchPrefs.setAsks('lnr:a', false);

      await NovelSearchPrefs.setAsks('lnr:a', true);

      expect(NovelSearchPrefs.asks('lnr:a'), isTrue);
      expect(NovelSearchPrefs.hidden, isEmpty);
    });

    test('both choices survive a restart', () async {
      await fresh();
      await NovelSearchPrefs.setAsks('lnr:b', false);
      await NovelSearchPrefs.setMerge(true);

      NovelSearchPrefs.setMerge(false);
      await NovelSearchPrefs.load();

      expect(NovelSearchPrefs.asks('lnr:b'), isFalse);
      expect(NovelSearchPrefs.merge, isTrue);
    });

    test('a change redraws the tab that is showing it', () async {
      await fresh();
      var redraws = 0;
      void listen() => redraws++;
      NovelSearchPrefs.revision.addListener(listen);
      addTearDown(() => NovelSearchPrefs.revision.removeListener(listen));

      await NovelSearchPrefs.setMerge(true);
      await NovelSearchPrefs.setAsks('lnr:a', false);

      expect(redraws, 2);
    });
  });
}
