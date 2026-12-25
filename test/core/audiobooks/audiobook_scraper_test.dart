import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:watch_app/core/audiobooks/audiobook_model.dart';
import 'package:watch_app/core/audiobooks/audiobook_scraper.dart';

String _fixture(String name) =>
    File('test/core/audiobooks/fixtures/$name').readAsStringSync();

void main() {
  group('WordPress listings', () {
    test('parses the real search page into titled, covered books', () {
      final books = AudiobookScraper.parseWordPressResults(
        _fixture('wp_search.html'),
        source: 'goldenaudiobooks',
      );

      expect(books, hasLength(2));
      expect(books.first.title, 'Brian Herbert - Dreamer of Dune');
      expect(
        books.first.pageUrl,
        'https://goldenaudiobooks.com/brian-herbert-dreamer-of-dune-audiobook/',
      );
      expect(books.first.coverImage, startsWith('https://'));
      expect(books.first.source, 'goldenaudiobooks');
    });

    test('reads a theme whose results are only headings, not articles', () {
      final books = AudiobookScraper.parseWordPressResults(
        _fixture('hotaudiobooks.html'),
        source: 'hotaudiobooks',
      );

      expect(books.length, greaterThan(5));
      expect(books.first.title, contains('Dune'));
      expect(books.map((b) => b.pageUrl).toSet(), hasLength(books.length));
    });

    test('reads a theme that also links results by rel=bookmark', () {
      final books = AudiobookScraper.parseWordPressResults(
        _fixture('bookaudiobooks.html'),
        source: 'bookaudiobooks',
      );

      expect(books.length, greaterThan(5));
      expect(books.first.title, contains('Sanderson'));
      expect(books.first.coverImage, startsWith('https://'));
    });

    test('keeps sidebar lists out of the results', () {
      final books = AudiobookScraper.parseWordPressResults(
        _fixture('soul_search.html'),
        source: 'audiobooks4soul',
      );

      expect(books, isNotEmpty);
      for (final book in books) {
        expect(book.pageUrl, contains('audiobooks4soul.com/'));
        expect(book.title.toLowerCase(), isNot(contains('random posts')));
      }
    });

    test('listings cap at the requested limit', () {
      final books = AudiobookScraper.parseWordPressResults(
        _fixture('hotaudiobooks.html'),
        source: 'hotaudiobooks',
        limit: 2,
      );

      expect(books, hasLength(2));
    });
  });

  group('title cleanup', () {
    test('strips the site decoration and entities', () {
      expect(
        AudiobookScraper.cleanTitle(
          'Brian Herbert, Kevin J. Anderson &#8211; Sandworms of Dune '
          'Audiobook Free',
        ),
        'Brian Herbert, Kevin J. Anderson - Sandworms of Dune',
      );
      expect(
        AudiobookScraper.cleanTitle('Frank Herbert &amp; Sons Audiobook'),
        'Frank Herbert & Sons',
      );
    });

    test('keeps a title that would otherwise clean to nothing', () {
      expect(AudiobookScraper.cleanTitle('Audiobook'), 'Audiobook');
    });
  });

  group('chapter extraction', () {
    test('finds chapter files from a WordPress detail page', () {
      const html = '''
        <audio><source src="https://cdn.example/uploads/Book/01.mp3?_=1"></audio>
        <img data-src="https://cdn.example/uploads/Book/cover.jpg">
        <a href="/uploads/Book/02.mp3">two</a>
      ''';

      final urls = AudiobookScraper.extractStreams(
        html,
        baseUrl: 'https://goldenaudiobooks.com/a-book/',
      );

      expect(urls, [
        'https://cdn.example/uploads/Book/01.mp3?_=1',
        'https://goldenaudiobooks.com/uploads/Book/02.mp3',
      ]);
    });

    test('picks up every chapter AudioAZ hides in its player script', () {
      final tracks = AudiobookScraper.parseAudioAzTracks(
        _fixture('audioaz_detail.html'),
      );

      expect(tracks.length, greaterThan(2));
      expect(tracks.first.title, contains('Chapter'));
      expect(tracks.every((t) => t.url.startsWith('https://')), isTrue);
      expect(tracks.map((t) => t.url).toSet(), hasLength(tracks.length));
      expect(tracks.any((t) => t.url.contains('?')), isFalse);
    });

    test('reads the encrypted blob list Audiobooks4Soul ships', () {
      final blobs = AudiobookScraper.parseSoulBlobs(
        _fixture('soul_playlist.html'),
      );

      expect(blobs.length, greaterThan(3));
      expect(
        blobs.every((b) => b.length > 40 && !b.startsWith('http')),
        isTrue,
      );
    });
  });

  group('AudioAZ search', () {
    test('parses cards whose title precedes the href', () {
      final books = AudiobookScraper.parseAudioAzSearch(
        _fixture('audioaz_search.html'),
      );

      expect(books, isNotEmpty);
      expect(books.first.title, 'Janet of the Dunes');
      expect(
        books.first.pageUrl,
        'https://audioaz.com/en/audiobook/janet-of-the-dunes-by-harriet-t-comstock',
      );
      expect(books.first.source, 'audioaz');
    });

    test('a card appearing twice becomes one book', () {
      final books = AudiobookScraper.parseAudioAzSearch(
        _fixture('audioaz_search.html'),
      );

      expect(books.map((b) => b.pageUrl).toSet(), hasLength(books.length));
    });
  });

  group('source registry', () {
    test('every wired source is also a known id', () {
      for (final source in AudiobookSource.values) {
        expect(AudiobookSource.byId(source.id), source);
        expect(source.site, startsWith('https://'));
      }
    });

    test('dropped sources stay documented', () {
      expect(droppedAudiobookSources.keys, containsAll(['audiozaic']));
    });

    test('WordPress sources are exactly the shared-parser sites', () {
      final wp = AudiobookSource.values.where((s) => s.isWordPress);
      expect(
        wp.map((s) => s.id),
        containsAll([
          'goldenaudiobooks',
          'fulllengthaudiobooks',
          'hotaudiobooks',
          'bookaudiobooks',
          'audiobooks4soul',
        ]),
      );
      expect(AudiobookSource.librivox.isWordPress, isFalse);
    });
  });

  group('merge and model', () {
    Audiobook book(String title, {String source = 'a', String cover = ''}) =>
        Audiobook(
          uuid: '$source-$title',
          audioBookId: title,
          dynamicSlugId: title,
          title: title,
          coverImage: cover,
          source: source,
          pageUrl: 'https://example/$title',
        );

    test('the same book from two sources survives once, keeping the cover', () {
      final merged = AudiobookScraper.deduplicate([
        book('Dune', source: 'one'),
        book('Dune!', source: 'two', cover: 'https://img/dune.jpg'),
      ]);

      expect(merged, hasLength(1));
      expect(merged.single.coverImage, 'https://img/dune.jpg');
    });

    test('different books are all kept', () {
      expect(
        AudiobookScraper.deduplicate([book('Dune'), book('Dune Messiah')]),
        hasLength(2),
      );
    });

    test('chapter JSON round-trips with its playback headers', () {
      final chapter = AudiobookChapter(
        title: 'Chapter 1',
        url: 'https://cdn/01.mp3',
        httpHeaders: {'Referer': 'https://goldenaudiobooks.com/'},
      );

      final copy = AudiobookChapter.fromJson(chapter.toJson());
      expect(copy.url, chapter.url);
      expect(copy.httpHeaders, chapter.httpHeaders);
    });
  });

  group('LibriVox via archive.org', () {
    test('metadata files become ordered chapters with their labels', () {
      final json =
          jsonDecode(_fixture('archive_metadata.json')) as Map<String, dynamic>;
      final identifier =
          (json['metadata'] as Map<String, dynamic>)['identifier'] as String;
      final files = (json['files'] as List).whereType<Map<String, dynamic>>();

      final chapters = [
        for (final f in files)
          if ('${f['name']}'.endsWith('.mp3'))
            AudiobookChapter(
              title: '${f['title']}',
              url:
                  'https://archive.org/download/$identifier/${Uri.encodeComponent('${f['name']}')}',
            ),
      ]..sort((a, b) => a.url.compareTo(b.url));

      expect(chapters, hasLength(3));
      expect(chapters.first.title, isNotEmpty);
      expect(chapters.first.url, contains('archive.org/download/$identifier'));
    });
  });
}
