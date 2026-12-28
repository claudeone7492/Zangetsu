// A BIF index packs every scrub frame into one file, so these read real index
// bytes — built here the way Plex writes them — through the same parser and
// track the seek bar uses, plus a downloaded file whose index sits beside it.

import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:watch_app/core/playback/seek_thumbs.dart';

/// A BIF file: 64-byte header, `count + 1` index entries, then the frames.
/// [unit] is the timestamp multiplier (ms per index unit), as the header says.
Uint8List buildBif({
  required List<int> timestamps,
  required List<List<int>> frames,
  int unit = 1000,
}) {
  expect(timestamps.length, frames.length);
  final count = frames.length;
  final tableEnd = 64 + (count + 1) * 8;
  final offsets = <int>[];
  var at = tableEnd;
  for (final f in frames) {
    offsets.add(at);
    at += f.length;
  }
  final bytes = Uint8List(at);
  final view = ByteData.sublistView(bytes);
  bytes.setRange(0, 8, const [0x89, 0x42, 0x49, 0x46, 0x0D, 0x0A, 0x1A, 0x0A]);
  view.setUint32(8, 0, Endian.little); // version
  view.setUint32(12, count, Endian.little);
  view.setUint32(16, unit, Endian.little);
  for (var i = 0; i < count; i++) {
    view.setUint32(64 + i * 8, timestamps[i], Endian.little);
    view.setUint32(64 + i * 8 + 4, offsets[i], Endian.little);
  }
  // Sentinel: closes the last frame.
  view.setUint32(64 + count * 8, 0xFFFFFFFF, Endian.little);
  view.setUint32(64 + count * 8 + 4, at, Endian.little);
  for (var i = 0; i < count; i++) {
    bytes.setRange(offsets[i], offsets[i] + frames[i].length, frames[i]);
  }
  return bytes;
}

final _bif = buildBif(
  timestamps: [0, 10, 20],
  frames: [
    [0xFF, 0xD8, 1, 1],
    [0xFF, 0xD8, 2, 2],
    [0xFF, 0xD8, 3, 3],
  ],
);

void main() {
  group('BIF index', () {
    test('every frame is a cue carrying its own bytes', () {
      final cues = SeekThumbs.parseBif(_bif);
      expect(cues, hasLength(3));
      expect(
        cues.map((c) => c.start),
        [Duration.zero, const Duration(seconds: 10), const Duration(seconds: 20)],
      );
      // Each frame covers the time until the next one starts.
      expect(cues.first.end, const Duration(seconds: 10));
      // The last keeps one frame's worth, so a scrub past the end still paints.
      expect(cues.last.end, const Duration(seconds: 30));
      expect(cues.first.imageBytes, [0xFF, 0xD8, 1, 1]);
      expect(cues[1].imageBytes, [0xFF, 0xD8, 2, 2]);
      expect(cues.last.imageUrl, isEmpty);
      expect(cues.first.crop, isNull);
    });

    test('a time picks the frame that covers it', () {
      final track = SeekThumbTrack.fromBif(_bif)!;
      expect(track.at(Duration.zero)!.imageBytes, [0xFF, 0xD8, 1, 1]);
      expect(track.at(const Duration(seconds: 9))!.imageBytes, [0xFF, 0xD8, 1, 1]);
      expect(track.at(const Duration(seconds: 10))!.imageBytes, [0xFF, 0xD8, 2, 2]);
      expect(track.at(const Duration(minutes: 5))!.imageBytes, [0xFF, 0xD8, 3, 3]);
    });

    test('the header multiplier is what the timestamps mean', () {
      final cues = SeekThumbs.parseBif(
        buildBif(
          timestamps: [0, 5],
          frames: [
            [1],
            [2],
          ],
          unit: 100,
        ),
      );
      expect(cues[1].start, const Duration(milliseconds: 500));
      // A header saying 0 means milliseconds, the value Plex writes.
      final zero = SeekThumbs.parseBif(
        buildBif(
          timestamps: [0, 5],
          frames: [
            [1],
            [2],
          ],
          unit: 0,
        ),
      );
      expect(zero[1].start, const Duration(seconds: 5));
    });

    test('a file that is not a BIF index parses to nothing', () {
      expect(SeekThumbs.parseBif(Uint8List(0)), isEmpty);
      expect(SeekThumbs.parseBif(Uint8List(200)), isEmpty);
      final wrongMagic = Uint8List.fromList(_bif)..[1] = 0x00;
      expect(SeekThumbs.parseBif(wrongMagic), isEmpty);
      // A count the file cannot hold is refused rather than read off the end.
      final lying = Uint8List.fromList(_bif);
      ByteData.sublistView(lying).setUint32(12, 1000, Endian.little);
      expect(SeekThumbs.parseBif(lying), isEmpty);
      expect(SeekThumbTrack.fromBif(wrongMagic), isNull);
    });
  });

  group('a downloaded file with an index beside it', () {
    late Directory dir;

    setUp(() async {
      dir = await Directory.systemTemp.createTemp('bif_test');
    });

    tearDown(() => dir.delete(recursive: true));

    Future<String> video(String name) async {
      final f = File('${dir.path}/$name');
      await f.writeAsBytes([0x00]);
      return f.path;
    }

    test('movie.bif next to movie.mkv is read', () async {
      final path = await video('movie.mkv');
      await File('${dir.path}/movie.bif').writeAsBytes(_bif);
      final track = await SeekThumbTrack.forLocalFile(path);
      expect(track, isNotNull);
      expect(track!.at(const Duration(seconds: 12))!.imageBytes, [0xFF, 0xD8, 2, 2]);
    });

    test('movie.mkv.bif is read too', () async {
      final path = await video('movie.mkv');
      await File('$path.bif').writeAsBytes(_bif);
      expect(await SeekThumbTrack.forLocalFile(path), isNotNull);
    });

    test('a file with no index has no track, and neither does a bad one', () async {
      final path = await video('movie.mkv');
      expect(await SeekThumbTrack.forLocalFile(path), isNull);
      await File('${dir.path}/movie.bif').writeAsBytes([1, 2, 3]);
      expect(await SeekThumbTrack.forLocalFile(path), isNull);
    });

    test('an index past the size budget is skipped, not held', () async {
      final path = await video('movie.mkv');
      await File('${dir.path}/movie.bif').writeAsBytes(_bif);
      expect(await SeekThumbTrack.forLocalFile(path, maxBytes: 32), isNull);
    });
  });

  group('drawing a frame', () {
    // A 1×1 PNG: enough to prove the bytes reach a decoded image.
    final png = Uint8List.fromList([
      0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D,
      0x49, 0x48, 0x44, 0x52, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
      0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4, 0x89, 0x00, 0x00, 0x00,
      0x0A, 0x49, 0x44, 0x41, 0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00,
      0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00, 0x00, 0x00, 0x00, 0x49,
      0x45, 0x4E, 0x44, 0xAE, 0x42, 0x60, 0x82,
    ]);

    testWidgets('a BIF frame decodes from its bytes, with no URL', (tester) async {
      final cue = SeekThumbCue(
        start: Duration.zero,
        end: const Duration(seconds: 10),
        imageBytes: png,
      );
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: SeekThumbFrame(cue: cue),
        ),
      );
      // Decoding is real work: give it the real clock.
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
      await tester.pumpAndSettle();
      expect(
        find.byWidgetPredicate(
          (w) => w is CustomPaint && w.painter is SeekThumbPainter,
        ),
        findsOne,
      );
    });

    testWidgets('a cue with neither bytes nor a URL draws nothing', (tester) async {
      await tester.pumpWidget(
        const Directionality(
          textDirection: TextDirection.ltr,
          child: SeekThumbFrame(
            cue: SeekThumbCue(start: Duration.zero, end: Duration(seconds: 1)),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(CustomPaint), findsNothing);
    });
  });
}
