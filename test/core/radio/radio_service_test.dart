import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:watch_app/core/radio/radio_service.dart';
import 'package:watch_app/core/radio/radio_station.dart';

String _fixture(String name) =>
    File('test/core/radio/fixtures/$name').readAsStringSync();

void main() {
  group('SomaFM channels.json', () {
    late List<RadioStation> stations;

    setUp(() {
      stations = RadioService.parseSomafmJson(_fixture('somafm_channels.json'));
    });

    test('one station per channel, named and identified', () {
      expect(stations, hasLength(2));
      for (final s in stations) {
        expect(s.id, startsWith('somafm:'));
        expect(s.name, startsWith('SomaFM: '));
        expect(s.source, 'somafm');
        expect(s.playlistUrl, endsWith('.pls'));
      }
    });

    test('the best playlist is an HTTPS one', () {
      for (final s in stations) {
        expect(s.playlistUrl, startsWith('https://'));
        expect(s.playlistUrl, isNot(contains('/nossl/')));
      }
    });

    test('the direct ice fallback is what plays if the pls never resolves', () {
      for (final s in stations) {
        expect(s.streamUrl, startsWith('https://ice1.somafm.com/'));
      }
    });

    test('sorted by listeners, loudest first', () {
      expect(
        stations.map((s) => s.listeners).toList(),
        orderedEquals(
          [...stations.map((s) => s.listeners)]..sort((a, b) => b.compareTo(a)),
        ),
      );
    });
  });

  group('Radio Browser list', () {
    late List<RadioStation> stations;

    setUp(() {
      stations = RadioService.parseRadioBrowserJson(
        _fixture('radio_browser.json'),
      );
    });

    test('a station with lastcheckok=0 is left out', () {
      expect(stations.map((s) => s.name), isNot(contains('Broken FM')));
      expect(stations, hasLength(2));
    });

    test('url_resolved wins over the raw url', () {
      for (final s in stations) {
        expect(s.streamUrl, startsWith('http'));
        expect(s.stationUuid, isNotNull);
        expect(s.id, 'rb:${s.stationUuid}');
      }
    });

    test('tags become a genre line of at most two', () {
      for (final s in stations) {
        expect(s.genre.split(' · ').length, lessThanOrEqualTo(2));
      }
    });
  });

  group('playlist parsing', () {
    test('a .pls file yields its FileN urls in order', () {
      const body = '''
[playlist]
numberofentries=2
File2=https://ice.example/second
File1=https://ice.example/first
Title1=One
''';
      expect(RadioService.parsePlaylistUrls(body), [
        'https://ice.example/first',
        'https://ice.example/second',
      ]);
    });

    test('an .m3u file yields its bare urls and skips comments', () {
      const body = '''
#EXTM3U
#EXTINF:-1,Station
http://ice.example/stream.mp3
https://ice.example/secure.mp3
''';
      expect(RadioService.parsePlaylistUrls(body), [
        'http://ice.example/stream.mp3',
        'https://ice.example/secure.mp3',
      ]);
    });

    test('garbage yields nothing rather than throwing', () {
      expect(
        RadioService.parsePlaylistUrls('<html>not a playlist</html>'),
        isEmpty,
      );
    });
  });

  group('dedupe', () {
    test('keeps the first of a repeated id and of a repeated url', () {
      RadioStation s(String id, String url) =>
          RadioStation(id: id, name: id, streamUrl: url);
      final out = RadioService.dedupeStations([
        s('a', 'https://x/1'),
        s('a', 'https://x/2'),
        s('b', 'https://x/1'),
        s('c', 'https://x/3/'),
        s('d', 'https://x/3'),
      ]);
      expect(out.map((e) => e.id), ['a', 'c']);
    });
  });

  group('station metadata', () {
    test('subtitle reads genre, codec and country without blanks', () {
      const s = RadioStation(
        id: 'x',
        name: 'X',
        streamUrl: 'https://x',
        genre: 'Jazz',
        codec: 'mp3',
        bitrate: 128,
        countryCode: 'US',
      );
      expect(s.subtitle, 'Jazz · MP3 128k · US');
      expect(
        const RadioStation(id: 'y', name: 'Y', streamUrl: 'https://y').subtitle,
        'Live Radio',
      );
    });

    test('a station survives a json round trip', () {
      final s = RadioStation.fromJson(
        json.decode(
              json.encode(
                const RadioStation(
                  id: 'rb:1',
                  name: 'Station',
                  streamUrl: 'https://s/1',
                  tags: ['jazz'],
                  nowPlaying: 'Track',
                  stationUuid: '1',
                ).toJson(),
              ),
            )
            as Map<String, dynamic>,
      );
      expect(s.id, 'rb:1');
      expect(s.tags, ['jazz']);
      expect(s.nowPlaying, 'Track');
    });
  });
}
