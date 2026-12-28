import 'dart:io';
import 'dart:ui' as ui;

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// One frame of a WebVTT thumbnail track (`thumbs.vtt`) — a sprite sheet shared
/// by many cues, each naming its crop with `#xywh=x,y,w,h`.
///
/// Ported from VyseTV 1.1.8 (`data/playback/seek_thumbs.dart`): the same
/// sprite-sheet format, so a stream that ships `thumbs.vtt` previews frames
/// while scrubbing without opening a second decoder.
@immutable
class SeekThumbCue {
  const SeekThumbCue({
    required this.start,
    required this.end,
    this.imageUrl = '',
    this.crop,
    this.imageBytes,
  });

  final Duration start;
  final Duration end;
  final String imageUrl;

  /// The sprite region holding this frame; null when the cue names a whole
  /// image, which is what a plain one-frame-per-file track looks like.
  final Rect? crop;

  /// The frame's own JPEG, for a track that hands out pictures rather than
  /// addresses — a BIF index packs every frame into one file, so there is no
  /// URL to name. Set instead of [imageUrl], never beside it.
  final Uint8List? imageBytes;
}

abstract final class SeekThumbs {
  /// Reads a WebVTT thumbnail track into cues, sorted by start time.
  ///
  /// [base] resolves the relative image paths, which is what a track next to a
  /// playlist normally uses.
  static List<SeekThumbCue> parseVtt(String text, Uri base) {
    final cues = <SeekThumbCue>[];
    final lines = text.replaceAll('\r\n', '\n').split('\n');
    Duration? start;
    Duration? end;
    for (final raw in lines) {
      final line = raw.trim();
      if (line.isEmpty) {
        start = end = null;
        continue;
      }
      if (line.contains('-->')) {
        final parts = line.split('-->');
        start = _time(parts.first.trim());
        end = _time(parts[1].trim().split(RegExp(r'\s+')).first);
        continue;
      }
      if (start == null || end == null) continue;
      if (line.startsWith('WEBVTT') || line.startsWith('NOTE')) continue;
      final hash = line.indexOf('#');
      final path = (hash < 0 ? line : line.substring(0, hash)).trim();
      if (path.isEmpty) continue;
      Rect? crop;
      if (hash >= 0) {
        final m = RegExp(
          r'xywh=(\d+),(\d+),(\d+),(\d+)',
        ).firstMatch(line.substring(hash + 1));
        if (m != null) {
          crop = Rect.fromLTWH(
            double.parse(m.group(1)!),
            double.parse(m.group(2)!),
            double.parse(m.group(3)!),
            double.parse(m.group(4)!),
          );
        }
      }
      cues.add(
        SeekThumbCue(
          start: start,
          end: end,
          imageUrl: base.resolve(path).toString(),
          crop: crop,
        ),
      );
      start = end = null;
    }
    cues.sort((a, b) => a.start.compareTo(b.start));
    return cues;
  }

  /// The thumbnail track an HLS master playlist names, or null when it names
  /// none. The `EXT-X-IMAGE-STREAM-INF` form is what `ffmpeg -write_xing`-style
  /// thumbnail packagers and servers like Jellyfin emit.
  static Uri? trackInMaster(String playlist, Uri masterUri) {
    for (final raw in playlist.replaceAll('\r\n', '\n').split('\n')) {
      final line = raw.trim();
      if (!line.startsWith('#EXT-X-IMAGE-STREAM-INF')) continue;
      final m = RegExp(r'URI="([^"]+)"').firstMatch(line);
      if (m != null) return masterUri.resolve(m.group(1)!);
    }
    return null;
  }

  /// Where a stream's thumbnail track usually sits: `thumbs.vtt` beside the
  /// playlist. Tried only when a media playlist names none of its own.
  static Uri? siblingTrack(String streamUrl) {
    final uri = Uri.tryParse(streamUrl);
    if (uri == null || !(uri.isScheme('http') || uri.isScheme('https'))) {
      return null;
    }
    final segments = [...uri.pathSegments]..removeLast();
    return uri.replace(pathSegments: [...segments, 'thumbs.vtt']);
  }

  /// Reads a BIF index — the pack Plex and Emby store beside a video, and the
  /// one most tools can generate — into cues whose frame is the JPEG itself.
  ///
  /// Layout: 64-byte header (magic `\x89BIF\r\n\x1a\n`, version, frame count,
  /// timestamp multiplier in ms) then `count + 1` 8-byte index entries of
  /// `timestamp, offset`, the last a sentinel closing the final frame. A file
  /// that doesn't parse returns no cues, so a stray `.bif` costs nothing.
  static List<SeekThumbCue> parseBif(Uint8List bytes) {
    if (bytes.length < 64 + 8) return const [];
    final data = ByteData.sublistView(bytes);
    const magic = [0x89, 0x42, 0x49, 0x46, 0x0D, 0x0A, 0x1A, 0x0A];
    for (var i = 0; i < magic.length; i++) {
      if (bytes[i] != magic[i]) return const [];
    }
    final count = data.getUint32(12, Endian.little);
    if (count == 0 || count > 100000) return const [];
    var scale = data.getUint32(16, Endian.little);
    if (scale == 0) scale = 1000;
    if (bytes.length < 64 + (count + 1) * 8) return const [];

    final cues = <SeekThumbCue>[];
    for (var i = 0; i < count; i++) {
      final at = 64 + i * 8;
      final start = data.getUint32(at, Endian.little) * scale;
      final from = data.getUint32(at + 4, Endian.little);
      final to = data.getUint32(at + 12, Endian.little);
      if (to <= from || from < 64 || to > bytes.length) continue;
      cues.add(
        SeekThumbCue(
          start: Duration(milliseconds: start),
          end: Duration(milliseconds: start),
          imageBytes: Uint8List.sublistView(bytes, from, to),
        ),
      );
    }
    // Each frame covers the time until the next one starts; the last keeps one
    // frame's worth, which is all a scrub past the end needs.
    for (var i = 0; i < cues.length; i++) {
      final gap = i + 1 < cues.length
          ? cues[i + 1].start - cues[i].start
          : (i > 0
                ? cues[i].start - cues[i - 1].start
                : const Duration(seconds: 10));
      final c = cues[i];
      cues[i] = SeekThumbCue(
        start: c.start,
        end: c.start + gap,
        imageBytes: c.imageBytes,
      );
    }
    return cues;
  }

  /// The BIF index that sits beside a local file, if there is one: Plex and
  /// Emby name it after the video (`movie.bif` next to `movie.mkv`), other
  /// tools append the extension (`movie.mkv.bif`). Both are tried.
  static File? bifBeside(String path) {
    final dot = path.lastIndexOf('.');
    final slash = path.lastIndexOf(Platform.pathSeparator);
    final stem = dot > slash ? path.substring(0, dot) : path;
    for (final candidate in ['$stem.bif', '$path.bif']) {
      final f = File(candidate);
      if (f.existsSync()) return f;
    }
    return null;
  }

  /// The cue covering [t], found by binary search; the nearest earlier one when
  /// [t] falls in a gap (tracks usually have none, but a scrub lands anywhere).
  static SeekThumbCue? at(List<SeekThumbCue> cues, Duration t) {
    if (cues.isEmpty) return null;
    var lo = 0;
    var hi = cues.length - 1;
    SeekThumbCue? earlier;
    while (lo <= hi) {
      final mid = (lo + hi) >> 1;
      final c = cues[mid];
      if (t < c.start) {
        hi = mid - 1;
        continue;
      }
      earlier = c;
      if (t < c.end) return c;
      lo = mid + 1;
    }
    return earlier;
  }

  static Duration? _time(String s) {
    final m = RegExp(
      r'^(?:(\d+):)?(\d{1,2}):(\d{1,2})(?:[.,](\d{1,3}))?$',
    ).firstMatch(s);
    if (m == null) return null;
    return Duration(
      hours: int.tryParse(m.group(1) ?? '') ?? 0,
      minutes: int.parse(m.group(2)!),
      seconds: int.parse(m.group(3)!),
      milliseconds: int.tryParse((m.group(4) ?? '0').padRight(3, '0')) ?? 0,
    );
  }
}

/// A stream's thumbnail track, fetched once and then read by time.
class SeekThumbTrack {
  SeekThumbTrack._(this.cues, this.headers);

  final List<SeekThumbCue> cues;
  final Map<String, String> headers;

  SeekThumbCue? at(Duration t) => SeekThumbs.at(cues, t);

  /// A track read from a BIF index's bytes.
  static SeekThumbTrack? fromBif(Uint8List bytes) {
    final cues = SeekThumbs.parseBif(bytes);
    return cues.isEmpty ? null : SeekThumbTrack._(cues, const {});
  }

  /// The BIF index beside a local file, or null when the file has none — the
  /// usual case, so this only stats two paths and stops.
  ///
  /// [maxBytes] caps what is held in memory while the player is open: an index
  /// past it is skipped rather than read, because the frames are views into
  /// this one buffer.
  static Future<SeekThumbTrack?> forLocalFile(
    String path, {
    int maxBytes = 50 * 1024 * 1024,
  }) async {
    try {
      final file = SeekThumbs.bifBeside(path);
      if (file == null) return null;
      if (await file.length() > maxBytes) return null;
      return fromBif(await file.readAsBytes());
    } catch (e) {
      debugPrint('[seek_thumbs] no BIF: $e');
      return null;
    }
  }

  /// The thumbnail track for [streamUrl], or null when the stream has none —
  /// which is the usual case, so this must stay cheap and quiet.
  ///
  /// An HLS master that names its own track wins; otherwise `thumbs.vtt`
  /// beside the playlist is tried, which is where packagers put it.
  static Future<SeekThumbTrack?> forStream(
    String streamUrl, {
    Map<String, String> headers = const {},
    Dio? dio,
  }) async {
    final uri = Uri.tryParse(streamUrl);
    if (uri == null || !(uri.isScheme('http') || uri.isScheme('https'))) {
      return null;
    }
    final client = dio ?? Dio();
    try {
      var track = SeekThumbs.siblingTrack(streamUrl);
      if (uri.path.endsWith('.m3u8')) {
        final master = await client.getUri<String>(
          uri,
          options: Options(
            responseType: ResponseType.plain,
            headers: {...headers, 'Accept': '*/*'},
            receiveTimeout: const Duration(seconds: 8),
          ),
        );
        final text = master.data ?? '';
        track = SeekThumbs.trackInMaster(text, uri) ?? track;
      }
      if (track == null) return null;
      final vtt = await client.getUri<String>(
        track,
        options: Options(
          responseType: ResponseType.plain,
          headers: {...headers, 'Accept': '*/*'},
          receiveTimeout: const Duration(seconds: 8),
        ),
      );
      final cues = SeekThumbs.parseVtt(vtt.data ?? '', track);
      return cues.isEmpty ? null : SeekThumbTrack._(cues, headers);
    } catch (e) {
      debugPrint('[seek_thumbs] no track: $e');
      return null;
    }
  }
}

/// One cue drawn at [width]×[height]: a crop of a sprite sheet, or a whole
/// frame from a BIF index. Resolving the picture lives here so the seek bar
/// only has to name the cue it wants.
class SeekThumbFrame extends StatefulWidget {
  const SeekThumbFrame({
    super.key,
    required this.cue,
    this.headers = const {},
    this.width = 168,
    this.height = 94,
  });

  final SeekThumbCue cue;
  final Map<String, String> headers;
  final double width;
  final double height;

  @override
  State<SeekThumbFrame> createState() => _SeekThumbFrameState();
}

class _SeekThumbFrameState extends State<SeekThumbFrame> {
  ui.Image? _image;
  SeekThumbCue? _shown;

  @override
  void initState() {
    super.initState();
    _resolve();
  }

  @override
  void didUpdateWidget(covariant SeekThumbFrame old) {
    super.didUpdateWidget(old);
    final was = old.cue;
    final now = widget.cue;
    if (was.imageUrl != now.imageUrl ||
        !identical(was.imageBytes, now.imageBytes)) {
      _resolve();
    }
  }

  void _resolve() {
    final cue = widget.cue;
    _shown = cue;
    final bytes = cue.imageBytes;
    if (bytes == null && cue.imageUrl.isEmpty) return;
    final ImageProvider provider = bytes != null
        ? MemoryImage(bytes)
        : NetworkImage(cue.imageUrl, headers: widget.headers);
    final stream = provider.resolve(ImageConfiguration.empty);
    late final ImageStreamListener listener;
    listener = ImageStreamListener(
      (info, _) {
        if (!mounted || !identical(_shown, cue)) {
          info.dispose();
          return;
        }
        setState(() => _image = info.image.clone());
        stream.removeListener(listener);
      },
      onError: (_, _) => stream.removeListener(listener),
    );
    stream.addListener(listener);
  }

  @override
  void dispose() {
    _image?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final img = _image;
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: Container(
        width: widget.width,
        height: widget.height,
        color: const Color(0xFF000000),
        child: img == null
            ? const SizedBox.shrink()
            : CustomPaint(
                painter: SeekThumbPainter(image: img, crop: widget.cue.crop),
              ),
      ),
    );
  }
}

/// Draws one sprite frame — a crop of [image] — into the box it is given.
class SeekThumbPainter extends CustomPainter {
  const SeekThumbPainter({required this.image, this.crop});

  final ui.Image image;
  final Rect? crop;

  @override
  void paint(Canvas canvas, Size size) {
    final src =
        crop ??
        Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble());
    canvas.drawImageRect(
      image,
      src,
      Offset.zero & size,
      Paint()..filterQuality = FilterQuality.medium,
    );
  }

  @override
  bool shouldRepaint(covariant SeekThumbPainter old) =>
      old.image != image || old.crop != crop;
}
