import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:media_kit/media_kit.dart';

import '../playback/pcm_probe.dart';
import 'silero_vad.dart';
import 'sound_sync.dart';

/// Hears where people speak in a film, for subtitles to be lined up with.
///
/// Two parts that must not be confused: [PcmProbe] gets the sound (the platform
/// decoder, because the player never exposes samples), and [SileroVad] judges it
/// (plain Dart, so the same on a phone and on a TV). This class is the join.
class SoundListener {
  SoundListener({
    PcmProbe probe = const PcmProbe(),
    this.loadModel = loadSilero,
  }) : _probe = probe;

  static const asset = 'assets/models/silero/ggml-silero-v6.2.0.bin';

  static SileroVad? _cached;

  /// Reads the bundled Silero weights once per process; ~885 KB and a few
  /// milliseconds of parsing, so it is not worth caching to disk.
  static Future<SileroVad> loadSilero() async {
    final cached = _cached;
    if (cached != null) return cached;
    final data = await rootBundle.load(asset);
    final model = SileroVad.parse(
      data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
    );
    return _cached = model;
  }

  final PcmProbe _probe;
  final Future<SileroVad> Function() loadModel;

  /// How long each stretch of sound is. Long enough for the pattern of lines
  /// to mean something, short enough to decode on a phone while it plays.
  static const stretch = 45.0;

  bool get supported => _probe.supported;

  /// Where to listen for a caption of [cues] on a film of [duration], with
  /// playback at [now]. Empty when the film is too short to bother.
  List<double> where(
    Iterable<(double, double, String)> cues,
    Duration duration,
    Duration now,
  ) => listenAt(
    spokenLines(cues),
    duration.inMilliseconds / 1000,
    now.inMilliseconds / 1000,
    length: stretch,
  );

  /// Hears one stretch. Null when the sound could not be decoded at all (an
  /// unsupported codec), which is different from hearing no speech.
  Future<Heard?> listen(
    String source, {
    Map<String, String>? headers,
    required double at,
    Duration length = const Duration(seconds: 45),
  }) async {
    final chunk = await _probe.decode(
      source: source,
      headers: headers,
      from: Duration(milliseconds: (at * 1000).round()),
      length: length,
    );
    if (chunk == null) return null;
    final model = await loadModel();
    final pcm = Int16List(chunk.samples.length);
    for (var i = 0; i < pcm.length; i++) {
      final v = (chunk.samples[i] * 32768).round();
      pcm[i] = v.clamp(-32768, 32767);
    }
    return Heard(chunk.startSeconds, model.detectSpeech(pcm));
  }

  /// Hears every place [where] picked, in order, skipping the ones the decoder
  /// could not read. [onHeard] runs after each stretch so a screen can count.
  Future<List<Heard>> listenAll(
    String source, {
    Map<String, String>? headers,
    required List<double> where,
    void Function(int done, int total)? onHeard,
    bool Function()? cancelled,
  }) async {
    final out = <Heard>[];
    for (var i = 0; i < where.length; i++) {
      if (cancelled?.call() ?? false) break;
      final h = await listen(
        source,
        headers: headers,
        at: where[i],
        length: Duration(milliseconds: (stretch * 1000).round()),
      );
      if (h != null) out.add(h);
      onHeard?.call(i + 1, where.length);
    }
    return out;
  }
}

/// The file a player is playing, as the decoder wants it: a local path, a
/// content:// document, or a URL with whatever headers the source needs.
({String source, Map<String, String>? headers})? mediaSourceOf(Media media) {
  final uri = media.uri;
  if (uri.isEmpty) return null;
  final headers = media.httpHeaders;
  return (
    source: uri,
    headers: headers == null || headers.isEmpty ? null : headers,
  );
}
