import 'package:flutter_test/flutter_test.dart';
import 'package:watch_app/core/models/video_source.dart';
import 'package:watch_app/core/scrapers_port/common.dart';
import 'package:watch_app/core/scrapers_port/port_adapter.dart';
import 'package:watch_app/core/scrapers_port/port_film_source.dart';
import 'package:watch_app/core/scrapers_port/port_knaben.dart';
import 'package:watch_app/core/scrapers_port/port_subtitles.dart';

/// A caption file as a source hands one back.
const _caption = SubtitleTrack(
  id: 'stream-1',
  provider: 'VidUp',
  lang: 'en',
  language: 'English',
  release: '',
  url: 'https://cdn.example/en.vtt',
);

void main() {
  test('every ported VyseTV source is registered', () {
    expect(allPortedFilmSources.length, 68);
    expect(allPortedFilmSources.map((s) => s.id).toSet().length, 68);
    expect(allPortedFilmSources.where((s) => s.scraper == null), isEmpty);
  });

  test('only verified sources are ever asked', () {
    expect(portedFilmSources, isNotEmpty);
    // The torrent index is not a scraper: nothing to verify against a site's
    // markup, and its rows only exist where a magnet can be played.
    for (final s in portedFilmSources.where((s) => s.id != KnabenSource.id)) {
      expect(verifiedSources.containsKey(s.id), isTrue, reason: s.id);
    }
    expect(
      portedFilmSources.length,
      lessThanOrEqualTo(allPortedFilmSources.length),
    );
  });

  test('a size ladder becomes one picker row per rung, best first', () {
    final rows = videoSourcesFrom(const [
      FoundStream(
        url: 'https://cdn.example/master.m3u8',
        server: 'Server 1',
        type: 'hls',
        audio: 'Hindi',
        qualities: [
          (label: '1080p', url: 'https://cdn.example/1080.m3u8'),
          (label: '720p', url: 'https://cdn.example/720.m3u8'),
        ],
      ),
    ], 'Cinejoy');

    expect(rows.map((r) => r.quality), ['1080p', '720p']);
    expect(rows.every((r) => r.container == SourceContainer.hls), isTrue);
    expect(rows.first.audioLang, 'Hindi');
    expect(rows.first.label, contains('Cinejoy'));
  });

  test('DASH is left for the player to sniff; a bare link reads as mp4', () {
    final rows = videoSourcesFrom(const [
      FoundStream(url: 'https://cdn.example/manifest.mpd', type: 'dash'),
      FoundStream(url: 'https://cdn.example/file', server: 'Link 2'),
    ], 'CNO');

    // The vendored classifier says 'dash' for a .mpd, which has no enum value
    // yet, so the player sniffs it.
    expect(rows.first.container, SourceContainer.unknown);
    expect(rows.first.quality, 'Auto');
    // A link that states nothing and has no extension is what VyseTV calls mp4.
    expect(rows.last.container, SourceContainer.mp4);
  });

  test('a source\u2019s own captions travel with the stream', () {
    final rows = videoSourcesFrom(const [
      FoundStream(
        url: 'https://cdn.example/master.m3u8',
        type: 'hls',
        subtitles: [_caption],
      ),
    ], 'VidUp');

    expect(rows.single.subtitles.single.url, 'https://cdn.example/en.vtt');
    expect(rows.single.subtitles.single.lang, 'en');
    expect(rows.single.subtitles.single.providerName, 'VidUp');
  });
}
