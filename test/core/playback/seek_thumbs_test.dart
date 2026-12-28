import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:watch_app/core/playback/seek_thumbs.dart';

const _vtt = '''
WEBVTT

00:00:00.000 --> 00:00:10.000
thumbs_001.jpg#xywh=0,0,160,90

00:00:10.000 --> 00:00:20.000
thumbs_001.jpg#xywh=160,0,160,90

00:00:20.000 --> 00:00:30.000
thumbs_002.jpg#xywh=0,0,160,90
''';

const _master = '''
#EXTM3U
#EXT-X-IMAGE-STREAM-INF:BANDWIDTH=12000,RESOLUTION=160x90,CODECS="jpeg",URI="images/thumbs.vtt"
#EXT-X-STREAM-INF:BANDWIDTH=800000,RESOLUTION=1280x720
720/index.m3u8
''';

void main() {
  final base = Uri.parse('https://cdn.example/hls/001/master.m3u8');

  test('reads sprite cues, resolving image paths', () {
    final cues = SeekThumbs.parseVtt(_vtt, base);
    expect(cues, hasLength(3));
    expect(cues.first.start, Duration.zero);
    expect(cues.first.end, const Duration(seconds: 10));
    expect(cues.first.imageUrl, 'https://cdn.example/hls/001/thumbs_001.jpg');
    expect(cues.first.crop, const Rect.fromLTWH(0, 0, 160, 90));
    expect(cues[1].crop, const Rect.fromLTWH(160, 0, 160, 90));
    expect(cues[2].imageUrl, 'https://cdn.example/hls/001/thumbs_002.jpg');
  });

  test('a cue without a crop names its whole image', () {
    final cues = SeekThumbs.parseVtt(
      'WEBVTT\n\n00:00:00.000 --> 00:00:05.000\nframe.jpg\n',
      base,
    );
    expect(cues.single.crop, isNull);
  });

  test('a plain timestamp and a comma decimal both parse', () {
    final cues = SeekThumbs.parseVtt(
      'WEBVTT\n\n00:01:02,500 --> 00:01:07.000\na.jpg\n',
      base,
    );
    expect(cues.single.start, const Duration(minutes: 1, seconds: 2, milliseconds: 500));
  });

  test('garbage lines are skipped, cues stay ordered', () {
    final cues = SeekThumbs.parseVtt(
      'WEBVTT\nNOTE a comment\n\n00:00:20.000 --> 00:00:30.000\nb.jpg\n\n'
      '00:00:00.000 --> 00:00:10.000\na.jpg\n',
      base,
    );
    expect([for (final c in cues) c.imageUrl.split('/').last], ['a.jpg', 'b.jpg']);
  });

  test('the time asked for picks its own cue', () {
    final cues = SeekThumbs.parseVtt(_vtt, base);
    expect(SeekThumbs.at(cues, const Duration(seconds: 5))!.imageUrl, endsWith('thumbs_001.jpg'));
    expect(SeekThumbs.at(cues, const Duration(seconds: 5))!.crop!.left, 0);
    expect(SeekThumbs.at(cues, const Duration(seconds: 15))!.crop!.left, 160);
    expect(SeekThumbs.at(cues, const Duration(seconds: 25))!.imageUrl, endsWith('thumbs_002.jpg'));
  });

  test('a time past the last cue keeps the last frame, not nothing', () {
    final cues = SeekThumbs.parseVtt(_vtt, base);
    expect(SeekThumbs.at(cues, const Duration(minutes: 5))!.imageUrl, endsWith('thumbs_002.jpg'));
    expect(SeekThumbs.at(const [], Duration.zero), isNull);
  });

  test('an HLS master naming an image stream is read', () {
    expect(
      SeekThumbs.trackInMaster(_master, base).toString(),
      'https://cdn.example/hls/001/images/thumbs.vtt',
    );
  });

  test('a master without an image stream names none', () {
    expect(
      SeekThumbs.trackInMaster('#EXTM3U\n#EXT-X-STREAM-INF:BANDWIDTH=1\n720.m3u8', base),
      isNull,
    );
  });

  test('the sibling track sits beside the playlist', () {
    expect(
      SeekThumbs.siblingTrack('https://cdn.example/hls/001/index.m3u8').toString(),
      'https://cdn.example/hls/001/thumbs.vtt',
    );
    expect(SeekThumbs.siblingTrack('/local/file.mkv'), isNull);
  });
}
