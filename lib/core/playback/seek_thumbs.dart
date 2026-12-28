import 'dart:ui' as ui;

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';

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
    required this.imageUrl,
    this.crop,
  });

  final Duration start;
  final Duration end;
  final String imageUrl;

  /// The sprite region holding this frame; null when the cue names a whole
  /// image, which is what a plain one-frame-per-file track looks like.
  final Rect? crop;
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
