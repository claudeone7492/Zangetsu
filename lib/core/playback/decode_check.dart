import 'dart:io' show Platform;

import 'package:flutter/services.dart';

import 'hls.dart';

/// One quality offered for a title, as far as the decoder question needs it.
typedef QualityAsk = ({
  String url,
  String codecs,
  int width,
  int height,
  double frameRate,
});

/// Whether this device's video decoders can play a stream's qualities, asked of
/// Android before one is played.
///
/// 4K is where devices differ: many decode 4K HEVC but not 4K H.264 at level
/// 5.1, or AV1 not at all. Handed such a quality anyway, the player shows a
/// black screen minutes in. Asking first turns that into a shorter list.
///
/// Only qualities above 1080p that name a codec and a size are asked about, and
/// never all of them: when every one would go, the list stays as it was, since
/// a device that under-reports is likelier than a device that can play nothing.
/// Anywhere but Android, or when the device cannot be asked, nothing changes.
///
/// Ported from VyseTV's `decode_check.dart`. The verdict vocabulary is shorter
/// here — 'yes' and 'no' — because this app's sources name a codec and a size
/// but no profile or level, which is what upstream's third verdict turns on.
abstract final class DecodeCheck {
  static const _channel = MethodChannel('com.spyou.watch_app/device');

  static bool? _hardwareAv1;
  static Future<bool?>? _hardwareAv1Flight;

  /// Stands in for the device in tests: an answer per quality asked.
  static List<String> Function(List<QualityAsk> asked)? debugAnswers;

  /// Stands in for the device in tests: the hardware AV1 answer.
  static bool? debugHardwareAv1;

  /// Hardware AV1 decode on this Android device, or null when it was not
  /// checked (another platform) or could not be asked.
  static bool? get cachedHardwareAv1 => debugHardwareAv1 ?? _hardwareAv1;

  static Future<bool?> hardwareAv1() async {
    if (debugHardwareAv1 != null) return debugHardwareAv1;
    if (_hardwareAv1 != null) return _hardwareAv1;
    if (!Platform.isAndroid) return null;
    return _hardwareAv1Flight ??= () async {
      try {
        final answer = await _channel.invokeMethod<bool>(
          'hasHardwareDecoder',
          {'mime': 'video/av01'},
        );
        _hardwareAv1 = answer;
        return answer;
      } catch (_) {
        return null;
      }
    }();
  }

  /// [all] without the qualities this device told us it cannot decode, best
  /// first unchanged otherwise. Returns [all] untouched when it cannot ask.
  static Future<List<QualityAsk>> playable(List<QualityAsk> all) async {
    if (all.isEmpty) return all;
    if (!Platform.isAndroid && debugAnswers == null) return all;

    final asked = [for (final q in all) if (_worthAsking(q)) q];
    if (asked.isEmpty) return all;

    List<String> answers;
    try {
      answers = debugAnswers != null
          ? debugAnswers!(asked)
          : [
              for (final a
                  in await _channel.invokeListMethod<Object?>('videoDecodable', {
                        'variants': [
                          for (final q in asked)
                            {
                              'mime': _mimeOf(q.codecs),
                              'width': q.width,
                              'height': q.height,
                              'frameRate': q.frameRate,
                            },
                        ],
                      }) ??
                      const <Object?>[])
                '$a',
            ];
    } catch (_) {
      return all;
    }
    if (answers.length != asked.length) return all;

    final verdict = {
      for (var i = 0; i < asked.length; i++) asked[i].url: answers[i],
    };
    final kept = [
      for (final q in all)
        if (verdict[q.url] != 'no') q,
    ];
    return kept.isEmpty ? all : kept;
  }

  static String _mimeOf(String codecs) => codecs.split(';').first.trim();

  /// A quality worth asking about: bigger than 1080p, and saying enough for the
  /// question to mean anything.
  static bool _worthAsking(QualityAsk q) =>
      q.codecs.trim().isNotEmpty &&
      q.width > 0 &&
      q.height > 0 &&
      (q.width > 2048 || q.height > 1088);
}

/// [variants] without the HLS rungs this device said it cannot decode, order
/// and identity unchanged. The ladder the quality sheet shows and the one
/// `hls-bitrate` can pin, so it is filtered once, here, rather than at each
/// caller.
Future<List<HlsVariant>> playableVariants(List<HlsVariant> variants) async {
  if (variants.isEmpty) return variants;
  final kept = await DecodeCheck.playable([
    for (final v in variants)
      (
        url: v.url,
        codecs: v.codecs,
        width: v.width,
        height: v.height,
        frameRate: v.frameRate,
      ),
  ]);
  if (kept.length == variants.length) return variants;
  final byUrl = {for (final v in variants) v.url: v};
  return [for (final k in kept) ?byUrl[k.url]];
}
