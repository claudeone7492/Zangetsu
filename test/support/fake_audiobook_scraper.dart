import 'dart:async';

import 'package:watch_app/core/audiobooks/audiobook_model.dart';
import 'package:watch_app/core/audiobooks/audiobook_scraper.dart';

Audiobook bookOf(String id, {String? title, String author = 'A Writer'}) =>
    Audiobook(
      uuid: id,
      audioBookId: id,
      dynamicSlugId: id,
      title: title ?? 'Book $id',
      author: author,
      coverImage: '',
      source: AudiobookSource.golden.id,
      pageUrl: 'https://example.test/$id',
    );

List<AudiobookChapter> chaptersOf(int count, {String prefix = 'Chapter'}) => [
  for (var i = 0; i < count; i++)
    AudiobookChapter(title: '$prefix ${i + 1}', url: 'https://cdn.test/$i.mp3'),
];

/// Answers every search with the same list, so a shelf fills without a network.
class FakeAudiobookScraper extends AudiobookScraper {
  FakeAudiobookScraper({List<Audiobook>? books, this.chapterCount = 3})
    : books = books ?? [bookOf('a'), bookOf('b')];

  final List<Audiobook> books;
  final int chapterCount;

  /// The queries the screens asked for, in order.
  final queries = <String>[];

  @override
  Future<List<Audiobook>> search(String query, {int perSource = 20}) async {
    queries.add(query);
    return books;
  }

  @override
  Stream<List<Audiobook>> searchProgressive(
    String query, {
    int perSource = 20,
  }) async* {
    queries.add(query);
    yield books;
  }

  @override
  Future<List<AudiobookChapter>> chapters(Audiobook book) async =>
      chaptersOf(chapterCount);
}
