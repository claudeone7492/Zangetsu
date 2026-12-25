import 'package:media_kit/media_kit.dart';

import 'mpv_net_options.dart';
import 'playback_prefs.dart';

/// mpv properties that keep a network stream read ahead of the playhead.
///
/// Shared by the main player and the trailer player. The trailer used to open
/// its stream with mpv's stock values — `demuxer-readahead-secs=1` and
/// `cache-pause-wait=3` — so any source that delivers at roughly realtime
/// (a YouTube muxed cut, a throttled CDN edge) played a couple of seconds,
/// held still for three, and repeated that for the whole clip: the "buffers
/// every five seconds" report, in a player that had none of the anti-buffering
/// tuning the film player got.
///
/// Pure so the exact values stay testable without a native player.
Map<String, String> streamingTuning({
  required int bufferSecs,
  required String maxBytes,
  required String maxBackBytes,
}) => {
  'cache': 'yes',
  'cache-secs': '$bufferSecs',
  'demuxer-readahead-secs': '$bufferSecs',
  'demuxer-max-bytes': maxBytes,
  'demuxer-max-back-bytes': maxBackBytes,
  // On an underrun mpv holds playback until a little is rebuffered, so the
  // tracks restart in lock-step instead of audio-ahead. Kept at 2s: long
  // enough to cover a dip, short enough that the recovery itself is not the
  // visible freeze.
  'cache-pause': 'yes',
  'cache-pause-wait': '2',
  // mpv's default is 60s. A connection that goes silent without an RST would
  // otherwise hold the cache thread for that whole minute with no error to
  // report; 20s bounds it, and with reconnect on the read resumes instead.
  'network-timeout': '20',
};

/// Applies [streamingTuning] plus the libavformat network options to [p].
///
/// The lavf strings are the progressive-file set here; a caller that opens HLS
/// re-applies the HLS variant per source (see [streamLavfOptions]).
///
/// Takes the platform player (`Player.platform`) so both call sites — the film
/// cubit's [NativePlayer] and the trailer route's plain `Player` — can pass
/// what they already hold.
Future<void> applyStreamingTuning(
  PlatformPlayer? platform,
  PlaybackPrefs prefs,
) async {
  // Only the native backend takes raw mpv properties.
  if (platform is! NativePlayer) return;
  final tuning = streamingTuning(
    bufferSecs: prefs.bufferSecs,
    maxBytes: prefs.bufferMaxBytes,
    maxBackBytes: prefs.bufferMaxBackBytes,
  );
  for (final entry in tuning.entries) {
    await platform.setProperty(entry.key, entry.value);
  }
  await platform.setProperty('stream-lavf-o', streamLavfOptions(hls: false));
  await platform.setProperty('demuxer-lavf-o', demuxerLavfOptions());
}
