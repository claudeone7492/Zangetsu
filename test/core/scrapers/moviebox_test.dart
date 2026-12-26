import 'package:flutter_test/flutter_test.dart';
import 'package:watch_app/core/scrapers_port/extra_scrapers.dart';

/// The shapes below are copied from live answers, 2026-12-26.
Map<String, dynamic> item(String title, {String? releaseDate}) => {
  'title': title,
  'subjectId': title.hashCode,
  'detailPath': title.toLowerCase().replaceAll(' ', '-'),
  if (releaseDate != null) 'releaseDate': releaseDate,
};

Map<String, dynamic> stream(
  String url, {
  Object? resolution = '',
  Object? duration,
  Object? size,
}) => {
  'url': url,
  'resolutions': resolution,
  if (duration != null) 'duration': duration,
  if (size != null) 'size': size,
};

void main() {
  group('which search result is the title', () {
    final fightClub = [
      item('Fight Club', releaseDate: '1999-10-15'),
      item('Fight Club 2', releaseDate: '2024-01-01'),
      item('Fight Against Evil', releaseDate: '2023-05-05'),
    ];

    test('the bare title wins over a longer one that mentions it', () {
      expect(movieBoxPick(fightClub, 'Fight Club')['title'], 'Fight Club');
    });

    test('an unrelated film is not accepted just because it came first', () {
      final only = [item('Hexed', releaseDate: '2026-11-25')];
      expect(movieBoxPick(only, 'Dune'), isNull);
    });

    test('a film of the wrong year is not the film', () {
      final dune = [item('Dune', releaseDate: '1984-12-14')];
      expect(movieBoxPick(dune, 'Dune', year: 2021), isNull);
      expect(movieBoxPick(dune, 'Dune', year: 1984)?['title'], 'Dune');
    });

    test('a dubbed copy loses to the original', () {
      final dubbed = item('Fight Club (Hindi)');
      final items = [dubbed, item('Fight Club')];

      expect(movieBoxPick(items, 'Fight Club')['title'], 'Fight Club');
      expect(movieBoxDub(dubbed), 'Hindi');
    });

    test('a series is listed per season, so the year is not a gate', () {
      final seasons = [item('Breaking Bad S5', releaseDate: '2012-07-15')];

      expect(
        movieBoxPick(seasons, 'Breaking Bad', year: 2008, tv: true)?['title'],
        'Breaking Bad S5',
      );
    });
  });

  group('the teaser the API hands an anonymous caller', () {
    test('23 seconds of 824 KB at resolution 0 is refused', () {
      final teaser = stream(
        'https://macdn.aoneroom.com/other/2026/10/10/x.mp4',
        resolution: '',
        duration: 23,
        size: '824720',
      );

      expect(movieBoxIsTeaser(teaser), isTrue);
    });

    test('a real 1080p file is not', () {
      final real = stream(
        'https://macdn.aoneroom.com/other/x.mp4',
        resolution: 1080,
        duration: 6960,
        size: '1610612736',
      );

      expect(movieBoxIsTeaser(real, runtime: 139), isFalse);
    });

    test('a file far shorter than the film is refused even with a resolution', () {
      final stub = stream(
        'https://macdn.aoneroom.com/other/x.mp4',
        resolution: 720,
        duration: 300,
        size: '50000000',
      );

      expect(movieBoxIsTeaser(stub, runtime: 139), isTrue);
    });

    test('a link that is not a link is refused', () {
      expect(movieBoxIsTeaser({'url': '/relative.mp4'}), isTrue);
    });
  });

  group('the files worth offering', () {
    test('the teaser is dropped and a real file is kept once', () {
      final files = movieBoxFiles([
        stream('https://cdn/x.mp4', resolution: '', duration: 23, size: '824720'),
        stream('https://cdn/y.mp4', resolution: 1080, duration: 6960, size: '1610612736'),
        stream('https://cdn/y.mp4', resolution: 1080, duration: 6960, size: '1610612736'),
      ], runtime: 139);

      expect(files, hasLength(1));
      expect(files.single.url, 'https://cdn/y.mp4');
      expect(files.single.quality, '1080p');
    });

    test('a file with no resolution is not labelled 1080p', () {
      final files = movieBoxFiles([
        stream('https://cdn/z.mp4', resolution: '', duration: 6960, size: '900000000'),
      ], runtime: 139);

      expect(files.single.quality, isEmpty);
    });

    test('only teasers leaves nothing to offer', () {
      final files = movieBoxFiles([
        stream('https://cdn/x.mp4', resolution: '', duration: 23, size: '824720'),
      ], runtime: 139);

      expect(files, isEmpty);
    });
  });
}
