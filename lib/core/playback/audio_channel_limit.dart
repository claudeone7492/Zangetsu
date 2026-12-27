import 'dart:math' as math;

/// The most channels decoded audio may reach the audio output with.
///
/// For outputs that cannot carry the source layout: stereo speakers and
/// headphones ([stereo]), or HDMI chains whose multichannel PCM stops at 5.1
/// ([surround51]) — Samsung eARC documents a 5.1 PCM maximum, and Fire TV
/// sticks drop 7.1 PCM to stereo. Nothing downstream of the TV is visible to
/// the platform APIs, so the viewer picks the limit.
///
/// [surround51] only shapes decoded PCM: a bitstream keeps its own layout, so
/// passthrough stays available. [stereo] decodes every track, so passthrough is
/// off while it is selected.
enum AudioChannelLimit {
  original('original', 'Source layout'),
  surround51('5.1', 'Downmix to 5.1'),
  stereo('stereo', 'Downmix to stereo');

  const AudioChannelLimit(this.id, this.label);

  final String id;
  final String label;

  static AudioChannelLimit fromId(String? id) => values.firstWhere(
    (l) => l.id == id,
    orElse: () => original,
  );

  /// mpv's `audio-channels` for this limit. The 5.1 value is a list so stereo
  /// sources stay stereo instead of being padded to 5.1, while 7.1 and 6.1 fold
  /// to 5.1 and quad or 5.0 are padded to it. A list also keeps the decoder's
  /// own downmix out of it: mpv only asks the decoder when the list has a single
  /// entry, which is what `stereo` relies on.
  String get mpvChannels => switch (this) {
    original => 'auto-safe',
    surround51 => 'stereo,5.1',
    stereo => 'stereo',
  };

  /// Whether the limit mixes the center channel away (only a stereo fold does),
  /// so only it takes the center boost.
  bool get foldsCenter => this == stereo;

  /// The center coefficient mpv's swresample wants, as Kodi sets it:
  /// `10^((-3 + boost)/20)`. Null when there is nothing to boost.
  String? centerMixLevel(int boostDb) => foldsCenter
      ? 'center_mix_level='
            '${math.pow(10, (-3 + boostDb.clamp(0, 12)) / 20).toStringAsFixed(4)}'
      : null;
}
