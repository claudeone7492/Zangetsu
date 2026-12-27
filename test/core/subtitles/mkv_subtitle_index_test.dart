import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:watch_app/core/subtitles/mkv_subtitle_index.dart';

// ── a tiny EBML writer, enough for the elements the reader looks at ──────────

Uint8List _id(int value) {
  final bytes = <int>[];
  var v = value;
  while (v > 0) {
    bytes.insert(0, v & 0xFF);
    v >>= 8;
  }
  return Uint8List.fromList(bytes);
}

Uint8List _size(int size) {
  // The shortest length whose marker bit leaves room for the value.
  var n = 1;
  while (size >= (1 << (7 * n)) - 1) {
    n++;
  }
  final out = Uint8List(n);
  out[0] = 1 << (8 - n);
  for (var i = n - 1; i >= 1; i--) {
    out[i] = size & 0xFF;
    size >>= 8;
  }
  out[0] |= size;
  return out;
}

Uint8List _uint(int value) {
  final bytes = <int>[];
  var v = value;
  do {
    bytes.insert(0, v & 0xFF);
    v >>= 8;
  } while (v > 0);
  return Uint8List.fromList(bytes);
}

Uint8List _element(int id, Uint8List payload) {
  final head = <int>[..._id(id), ..._size(payload.length)];
  return Uint8List.fromList([...head, ...payload]);
}

Uint8List _cat(List<Uint8List> parts) =>
    Uint8List.fromList([for (final p in parts) ...p]);

Uint8List _text(int id, String value) =>
    _element(id, Uint8List.fromList(value.codeUnits));

Uint8List _track({
  required int number,
  required int type,
  required String codec,
  String lang = 'eng',
}) => _element(
  0xAE,
  _cat([
    _element(0xD7, _uint(number)),
    _element(0x83, _uint(type)),
    _text(0x86, codec),
    _text(0x22B59C, lang),
  ]),
);

Uint8List _cue(int timeMs, int track, {int? durationMs}) => _element(
  0xBB,
  _cat([
    _element(0xB3, _uint(timeMs)),
    _element(
      0xB7,
      _cat([
        _element(0xF7, _uint(track)),
        if (durationMs != null) _element(0xB2, _uint(durationMs)),
      ]),
    ),
  ]),
);

Uint8List _matroska({
  required List<Uint8List> tracks,
  required List<Uint8List> cues,
  int timestampScale = 1000000,
}) {
  final ebml = _element(
    0x1A45DFA3,
    _cat([_text(0x4282, 'matroska'), _element(0x4287, _uint(4))]),
  );
  final segment = _element(
    0x18538067,
    _cat([
      _element(0x1549A966, _element(0x2AD7B1, _uint(timestampScale))),
      _element(0x1654AE6B, _cat(tracks)),
      _element(0x1C53BB6B, _cat(cues)),
    ]),
  );
  return _cat([ebml, segment]);
}

Future<List<MkvSubtitleTrack>?> _readBytes(Uint8List bytes) async {
  final dir = await Directory.systemTemp.createTemp('mkv_index_test');
  final file = File('${dir.path}/sample.mkv');
  await file.writeAsBytes(bytes);
  try {
    return await MkvSubtitleIndex.read(file.path);
  } finally {
    await dir.delete(recursive: true);
  }
}

/// Matcher for an inclusive (start, end) pair, allowing for float maths.
Matcher _pair(double start, double end) => predicate<(double, double)>(
  (p) => (p.$1 - start).abs() < 1e-6 && (p.$2 - end).abs() < 1e-6,
  'pair near ($start, $end)',
);

void main() {
  test('reads a subtitle track and its line times from the index', () async {
    final tracks = await _readBytes(
      _matroska(
        tracks: [
          _track(number: 1, type: 0x01, codec: 'V_MPEG4/ISO/AVC'),
          _track(number: 2, type: 0x11, codec: 'S_TEXT/UTF8', lang: 'spa'),
        ],
        cues: [
          _cue(1000, 1),
          _cue(2000, 2, durationMs: 1500),
          _cue(6000, 2, durationMs: 2000),
          _cue(12000, 2, durationMs: 900),
        ],
      ),
    );

    expect(tracks, isNotNull);
    expect(tracks, hasLength(1));
    final track = tracks!.single;
    expect(track.number, 2);
    expect(track.codec, 'S_TEXT/UTF8');
    expect(track.lang, 'spa');
    expect(track.text, isTrue);
    expect(track.timed, isTrue);
    // The index counts from the film's first cue (1 s), so the lines are
    // re-based to the film: 2 s -> 1 s, 6 s -> 5 s, 12 s -> 11 s.
    expect(track.lines, hasLength(3));
    expect(track.lines[0], _pair(1.0, 2.5));
    expect(track.lines[1], _pair(5.0, 7.0));
    expect(track.lines[2], _pair(11.0, 11.9));
  });

  test('a track with no durations gets a guessed end per line', () async {
    final tracks = await _readBytes(
      _matroska(
        tracks: [_track(number: 3, type: 0x11, codec: 'S_TEXT/ASS')],
        cues: [_cue(0, 3), _cue(2000, 3)],
      ),
    );

    final track = tracks!.single;
    expect(track.timed, isFalse);
    // Up to the next line, less a hair, so lines don't touch.
    expect(track.lines[0].$2, greaterThan(1.9));
    expect(track.lines[0].$2, lessThanOrEqualTo(1.95));
  });

  test('a file with no subtitle track has none', () async {
    final tracks = await _readBytes(
      _matroska(
        tracks: [_track(number: 1, type: 0x01, codec: 'V_MPEG4/ISO/AVC')],
        cues: [_cue(0, 1)],
      ),
    );
    expect(tracks, isEmpty);
  });

  test('something that is not Matroska reads as null', () async {
    final tracks = await _readBytes(
      Uint8List.fromList(List<int>.generate(200, (i) => i & 0xFF)),
    );
    expect(tracks, isNull);
  });
}
