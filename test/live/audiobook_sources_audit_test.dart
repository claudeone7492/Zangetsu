@Tags(['live'])
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:watch_app/core/audiobooks/audiobook_model.dart';
import 'package:watch_app/core/audiobooks/audiobook_scraper.dart';

/// Hits every wired audiobook source for real. This is the test that decides
/// whether a source belongs in [AudiobookSource]: if a source stops answering
/// here, take it out of the enum instead of shipping a spinner.
///
///   flutter test test/live/audiobook_sources_audit_test.dart --tags live
void main() {
  final scraper = AudiobookScraper();

  /// LibriVox is public-domain only, so a modern title like Dune finds nothing
  /// there by design; Sherlock is the fallback query for that source.
  String queryFor(AudiobookSource source) =>
      source == AudiobookSource.librivox ? 'sherlock' : 'dune';

  test(
    'every wired source answers a search',
    () async {
      final answered = <String, int>{};
      for (final source in AudiobookSource.values) {
        final books = await _retry(() => scraper.search(queryFor(source)));
        answered[source.id] = books.where((b) => b.source == source.id).length;
      }

      // ignore: avoid_print
      print('audiobook sources answered: $answered');
      for (final source in AudiobookSource.values) {
        expect(
          answered[source.id],
          greaterThan(0),
          reason: '${source.id} answered nothing for "${queryFor(source)}"',
        );
      }
    },
    timeout: const Timeout(Duration(minutes: 8)),
  );

  test(
    'the first book of each source yields playable chapters',
    () async {
      for (final source in AudiobookSource.values) {
        final books = await _retry(() => scraper.search(queryFor(source)));
        final mine = books.where((b) => b.source == source.id).toList();
        expect(mine, isNotEmpty, reason: '${source.id} had no results');

        var chapters = <AudiobookChapter>[];
        for (final book in mine.take(3)) {
          chapters = await scraper.chapters(book);
          if (chapters.isNotEmpty) break;
        }
        // ignore: avoid_print
        print(
          '${source.id}: ${chapters.length} chapters'
          '${chapters.isEmpty ? '' : ' (first: ${chapters.first.title})'}',
        );
        expect(
          chapters,
          isNotEmpty,
          reason: '${source.id} listed books but gave no chapters',
        );
        expect(
          chapters.every((c) => c.url.startsWith('http')),
          isTrue,
          reason: '${source.id} produced a chapter without an absolute url',
        );
      }
    },
    timeout: const Timeout(Duration(minutes: 12)),
  );
}

Future<List<Audiobook>> _retry(Future<List<Audiobook>> Function() run) async {
  try {
    return await run();
  } catch (_) {
    return run();
  }
}
