import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart';

/// A stretch of a file's sound, decoded to 16 kHz mono samples.
class PcmChunk {
  const PcmChunk({required this.startSeconds, required this.samples});

  /// Where in the file the first sample sits.
  final double startSeconds;

  /// Mono, 16 kHz, in [-1, 1].
  final Float32List samples;

  double get endSeconds => startSeconds + samples.length / PcmProbe.rate;
}

/// Decodes sound the player cannot hand over.
///
/// mpv decodes straight to the speaker on Android, so there is no PCM to take
/// from it — which is what kept subtitle sync by ear blocked. This asks the
/// platform's own decoder for one stretch at a time instead
/// (`AudioPcm.kt`, channel `zangetsu/pcm`): local files, content:// documents
/// and http(s) links with headers all work, because the sound of a stream is
/// the same sound.
class PcmProbe {
  const PcmProbe({
    MethodChannel channel = const MethodChannel(channelName),
    bool? isSupported,
  }) : _channel = channel,
       _isSupported = isSupported;

  static const channelName = 'zangetsu/pcm';

  /// What the decoder resamples to: the speech detector's own rate.
  static const rate = 16000;

  final MethodChannel _channel;
  final bool? _isSupported;

  /// False where there is no native decoder (iOS, desktop, tests): the caller
  /// then says it cannot listen instead of pretending to hear nothing.
  bool get supported => _isSupported ?? Platform.isAndroid;

  /// Decodes [length] of sound from [from] in [source].
  ///
  /// Null means the source has no audio this device can decode, which is a
  /// normal answer (a video whose codec is missing) and not an error.
  Future<PcmChunk?> decode({
    required String source,
    Map<String, String>? headers,
    required Duration from,
    Duration length = const Duration(seconds: 45),
  }) async {
    if (!supported) return null;
    try {
      final bytes = await _channel.invokeMethod<Uint8List>('decode', {
        'source': source,
        'startMs': from.inMilliseconds,
        'seconds': length.inMilliseconds / 1000,
        'headers': ?headers,
      });
      if (bytes == null || bytes.lengthInBytes < 4) return null;
      // ByteData, not asInt16List: the platform may hand back a view whose
      // offset is odd, and a typed-data view demands alignment.
      final data = ByteData.sublistView(bytes);
      final count = data.lengthInBytes ~/ 2;
      final samples = Float32List(count);
      for (var i = 0; i < count; i++) {
        samples[i] = data.getInt16(i * 2, Endian.little) / 32768;
      }
      return PcmChunk(
        startSeconds: from.inMilliseconds / 1000,
        samples: samples,
      );
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }
}
