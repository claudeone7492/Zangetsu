
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:watch_app/core/trailer/trailer_service.dart';
import 'package:watch_app/core/youtube/youtube_gateway.dart';

YoutubeVideoInfo _video(
  String id,
  String title, {
  String author = 'Some Channel',
  int seconds = 150,
  int? year,
}) => YoutubeVideoInfo(
  id: id,
  title: title,
  author: author,
  duration: Duration(seconds: seconds),
  published: year == null ? null : DateTime(year, 6, 1),
);

class _RecordingSearch implements YoutubeGateway {
  _RecordingSearch(this.results);
  final List<YoutubeVideoInfo> results;
  final List<String> queries = [];

  @override
  Future<List<YoutubeVideoInfo>> search(String query, {int page = 1}) async {
    queries.add(query);
    return page == 1 ? results : const [];
  }

  @override
  Future<YoutubeVideoInfo?> video(String id) async => null;

  @override
  Future<List<YoutubeRendition>> renditions(String id) async => const [];

  @override
  void dispose() {}
}

class _OfflineSearch implements YoutubeGateway {
  @override
  Future<List<YoutubeVideoInfo>> search(String query, {int page = 1}) async =>
      throw StateError('offline');

  @override
  Future<YoutubeVideoInfo?> video(String id) async => null;

  @override
  Future<List<YoutubeRendition>> renditions(String id) async => const [];

  @override
  void dispose() {}
}

void main() {
  group('pickTrailer', () {
    // A search page as YouTube actually returns it: a review, a re-upload, the
    // studio upload, and the film itself.
    final page = [
      _video(
        'review1',
        'Avengers Endgame - Movie Review',
        author: 'Screen Junkies',
        seconds: 14 * 60,
      ),
      _video(
        'upload2',
        'AVENGERS: ENDGAME Official Trailer (2019)',
        author: 'Trailer Zone',
      ),
      _video(
        'studio3',
        "Marvel Studios' Avengers: Endgame - Official Trailer",
        author: 'Marvel Entertainment',
      ),
      _video(
        'full4',
        'Avengers: Endgame | Full Movie HD',
        author: 'Free Movies',
        seconds: 3 * 60 * 60,
      ),
    ];

    test('picks the studio trailer over a re-upload, a review and the film', () {
      expect(
        TrailerService.pickTrailer(page, title: 'Avengers: Endgame'),
        'studio3',
      );
    });

    test('a review never wins, even as the only result that names the title',
        () {
      final onlyReview = [
        for (final video in page)
          if (video.id == 'review1') video,
      ];
      expect(
        TrailerService.pickTrailer(onlyReview, title: 'Avengers: Endgame'),
        isNull,
      );
    });

    test('a full film is not a trailer', () {
      final onlyFilm = [
        for (final video in page)
          if (video.id == 'full4') video,
      ];
      expect(
        TrailerService.pickTrailer(onlyFilm, title: 'Avengers: Endgame'),
        isNull,
      );
    });

    test('a result for a different title is rejected, not autoplayed', () {
      final wrongFilm = [
        _video(
          'other1',
          'Interstellar - Official Trailer',
          author: 'Warner Bros. UK',
        ),
        _video(
          'other2',
          'The Batman - Main Trailer',
          author: 'Warner Bros. Pictures',
        ),
      ];
      expect(
        TrailerService.pickTrailer(wrongFilm, title: 'Avengers: Endgame'),
        isNull,
      );
    });

    test('the release year breaks a tie between two official trailers', () {
      final two = [
        _video('old', 'Dune Official Trailer', author: 'Warner Bros. Pictures'),
        _video(
          'new',
          'Dune: Part Two | Official Trailer',
          author: 'Warner Bros. Pictures',
          year: 2024,
        ),
      ];
      expect(
        TrailerService.pickTrailer(two, title: 'Dune: Part Two', year: '2024'),
        'new',
      );
    });

    test('an unknown length does not beat a known trailer length', () {
      final two = [
        _video('unknown', 'Sinners | Official Trailer', seconds: 0),
        _video('known', 'Sinners | Official Trailer', seconds: 120),
      ];
      expect(TrailerService.pickTrailer(two, title: 'Sinners'), 'known');
    });

    test('an empty page resolves nothing', () {
      expect(TrailerService.pickTrailer([], title: 'Dune'), isNull);
    });
  });

  group('searchTrailerId', () {
    test('asks for the official trailer, with the year', () async {
      final search = _RecordingSearch([
        _video(
          'dune',
          'Dune: Part Two | Official Trailer',
          author: 'Warner Bros. Pictures',
        ),
      ]);
      final service = TrailerService(Dio(), search: search);
      final id = await service.searchTrailerId(
        title: 'Dune: Part Two',
        year: '2024',
      );
      expect(id, 'dune');
      expect(search.queries.single, contains('official trailer'));
      expect(search.queries.single, contains('2024'));
    });

    test('an offline search resolves to null instead of throwing', () async {
      final service = TrailerService(Dio(), search: _OfflineSearch());
      expect(await service.searchTrailerId(title: 'Dune'), isNull);
    });
  });
}
