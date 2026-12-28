import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:watch_app/core/manga/cross_source_merge.dart';
import 'package:watch_app/core/manga/manga_mirrors.dart';
import 'package:watch_app/core/models/episode.dart';
import 'package:watch_app/core/models/media_item.dart';
import 'package:watch_app/core/models/provider_info.dart';

MediaItem _item(
  String title, {
  String sourceId = 'mihon.mangadex',
  String id = '1',
  ProviderType type = ProviderType.manga,
  String? cover,
}) => MediaItem(
  id: id,
  title: title,
  url: 'https://site.test/$id',
  type: type,
  sourceId: sourceId,
  cover: cover,
);

Episode _ch(String title, double? number) =>
    Episode(id: title, title: title, url: 'https://site.test/$title', number: number);

void main() {
  group('normalizeTitleKey', () {
    test('spelling, punctuation, tags and a leading "the" all go', () {
      expect(
        normalizeTitleKey('The 100 Girlfriends (Official)'),
        '100girlfriends',
      );
      expect(normalizeTitleKey('Solo Leveling [Colored]'), 'sololeveling');
      expect(normalizeTitleKey('One Piece {Manga}'), 'onepiece');
    });

    test('titlesMatch needs a real title, not fragments', () {
      expect(titlesMatch('Solo Leveling', 'solo-leveling'), isTrue);
      expect(titlesMatch('Solo Leveling', 'Solo Leveling: Ragnarok'), isFalse);
      expect(titlesMatch('A', 'a'), isFalse);
    });
  });

  group('mergeByTitle', () {
    test('the same title from three sites becomes one group', () {
      final groups = mergeByTitle(
        items: [
          _item('Solo Leveling', sourceId: 'a', id: '1'),
          _item('solo leveling', sourceId: 'b', id: '2'),
          _item('Solo Leveling', sourceId: 'c', id: '3'),
        ],
        titleOf: (m) => m.title,
        idOf: (m) => m.id,
        coverOf: (m) => m.cover ?? '',
        sourceKeyOf: (m) => m.sourceId,
      );
      expect(groups, hasLength(1));
      expect(groups.single.sourceCount, 3);
    });

    test('one item per source, and the one with a cover leads', () {
      final groups = mergeByTitle(
        items: [
          _item('Solo', sourceId: 'a', id: '1'),
          _item('Solo', sourceId: 'b', id: '2', cover: 'https://c/1.jpg'),
          _item('Solo', sourceId: 'b', id: '3'),
        ],
        titleOf: (m) => m.title,
        idOf: (m) => m.id,
        coverOf: (m) => m.cover ?? '',
        sourceKeyOf: (m) => m.sourceId,
      );
      expect(groups.single.primary.id, '2');
      expect(groups.single.alternates.map((m) => m.id), ['1']);
    });

    test('duplicate ids are counted once', () {
      final groups = mergeByTitle(
        items: [_item('Solo', id: '1'), _item('Other', id: '1')],
        titleOf: (m) => m.title,
        idOf: (m) => m.id,
        coverOf: (m) => m.cover ?? '',
      );
      expect(groups, hasLength(1));
      expect(groups.single.primary.title, 'Solo');
    });
  });

  group('chapter matching', () {
    final chapters = [
      _ch('Chapter 1', 1),
      _ch('Chapter 2', 2),
      _ch('Chapter 3', 3),
    ];

    test('the same chapter number wins', () {
      expect(
        bestMatchingChapterIndex(chapters, previousNumber: 2, fallbackIndex: 0),
        1,
      );
    });

    test('the number is read from the label when there is none', () {
      expect(
        bestMatchingChapterIndex(chapters, previousLabel: 'Chapter 3'),
        2,
      );
    });

    test('a chapter the other site lacks falls back to the index given', () {
      expect(
        bestMatchingChapterIndex(chapters, previousNumber: 99, fallbackIndex: 1),
        1,
      );
    });

    test('chapterNumberFromLabel reads the usual shapes', () {
      expect(chapterNumberFromLabel('Chapter 12'), 12);
      expect(chapterNumberFromLabel('Ch. 12.5'), 12.5);
      expect(chapterNumberFromLabel('7'), 7);
      expect(chapterNumberFromLabel('Extra'), isNull);
    });
  });

  group('links store', () {
    setUp(() async {
      Hive.init('./.dart_tool/hive_test_${DateTime.now().microsecondsSinceEpoch}');
      await Hive.openBox<dynamic>(MergedMangaLinks.boxName);
    });

    tearDown(() async {
      await Hive.box<dynamic>(MergedMangaLinks.boxName).deleteFromDisk();
    });

    test('links survive a round trip, and are deduplicated', () async {
      const a = MangaMirror(
        sourceId: 'mihon.a',
        id: '1',
        url: 'https://a.test/1',
        title: 'Solo',
        cover: 'https://a.test/1.jpg',
      );
      const b = MangaMirror(
        sourceId: 'mihon.b',
        id: '2',
        url: 'https://b.test/2',
        title: 'Solo',
      );
      await MergedMangaLinks.addAll('solo', [a, a, b]);
      final back = MergedMangaLinks.linksFor('solo');
      expect(back, hasLength(2));
      expect(back.first.cover, 'https://a.test/1.jpg');

      await MergedMangaLinks.removeLink('solo', a);
      expect(MergedMangaLinks.linksFor('solo').map((m) => m.id), ['2']);
    });

    test('an empty set removes the title', () async {
      const a = MangaMirror(
        sourceId: 'mihon.a',
        id: '1',
        url: 'https://a.test/1',
        title: 'Solo',
      );
      await MergedMangaLinks.addAll('solo', [a]);
      await MergedMangaLinks.setLinks('solo', const []);
      expect(MergedMangaLinks.linksFor('solo'), isEmpty);
    });
  });

  group('find', () {
    test('asks the sources given, never the title own source', () async {
      final asked = <String>[];
      final out = await MangaMirrors.find(
        'Solo Leveling',
        sourceIds: ['own', 'a', 'b'],
        ownSourceId: 'own',
        search: (id, q) async {
          asked.add(id);
          return [_item('Solo Leveling', sourceId: id, id: id)];
        },
      );
      expect(asked, ['a', 'b']);
      expect(out.map((m) => m.sourceId), ['a', 'b']);
    });

    test('a source that throws or runs late does not lose the others', () async {
      final out = await MangaMirrors.find(
        'Solo',
        sourceIds: ['bad', 'slow', 'good'],
        timeout: const Duration(milliseconds: 50),
        search: (id, q) async {
          if (id == 'bad') throw StateError('down');
          if (id == 'slow') {
            await Future<void>.delayed(const Duration(seconds: 5));
            return [_item('Solo', sourceId: id, id: id)];
          }
          return [_item('Solo', sourceId: id, id: id)];
        },
      );
      expect(out.map((m) => m.sourceId), ['good']);
    });

    test('other titles, other types and duplicates are dropped', () async {
      final out = await MangaMirrors.find(
        'Solo Leveling',
        sourceIds: ['a'],
        search: (id, q) async => [
          _item('Solo Leveling: Ragnarok', sourceId: id, id: 'x'),
          _item('Solo Leveling', sourceId: id, id: 'y', type: ProviderType.movie),
          _item('Solo Leveling', sourceId: id, id: 'z'),
          _item('Solo Leveling', sourceId: id, id: 'z'),
        ],
      );
      expect(out.map((m) => m.id), ['z']);
    });

    test('the exact title comes first', () async {
      final out = await MangaMirrors.find(
        'Solo Leveling',
        sourceIds: ['a'],
        search: (id, q) async => [
          _item('Solo Leveling Anthology', sourceId: id, id: '1'),
          _item('Solo Leveling (Official)', sourceId: id, id: '2'),
        ],
      );
      expect(out.map((m) => m.id), ['2']);
    });

    test('an empty title asks nothing', () async {
      var calls = 0;
      final out = await MangaMirrors.find(
        ' ',
        sourceIds: ['a'],
        search: (id, q) async {
          calls++;
          return const [];
        },
      );
      expect(out, isEmpty);
      expect(calls, 0);
    });
  });

  test('chaptersOf sorts by number and answers empty on failure', () async {
    final sorted = await MangaMirrors.chaptersOf(
      const MangaMirror(sourceId: 'a', id: '1', url: 'u', title: 't'),
      chapters: (_) async => [_ch('Chapter 2', 2), _ch('Chapter 1', 1)],
    );
    expect(sorted.map((c) => c.number), [1, 2]);

    final failed = await MangaMirrors.chaptersOf(
      const MangaMirror(sourceId: 'a', id: '1', url: 'u', title: 't'),
      chapters: (_) async => throw StateError('down'),
    );
    expect(failed, isEmpty);
  });

  test('indexFor lands on the chapter being read', () {
    final chapters = [_ch('Chapter 1', 1), _ch('Chapter 2', 2)];
    expect(
      MangaMirrors.indexFor(chapters, current: _ch('Chapter 2', 2)),
      1,
    );
    expect(
      MangaMirrors.indexFor(chapters, current: null, fallback: 0),
      0,
    );
  });
}
