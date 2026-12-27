/// Why a video did not play, in plain words for the middle of the screen.
///
/// The player used to say nothing: the spinner went and the screen stayed black
/// and silent. An engine message is turned into something a person can act on,
/// and anything not recognised is shown as it is with the addresses cut out.
///
/// Ported from VyseTV's `playback_failure.dart`, minus the mpv half-track log
/// lines (`droppedPart`): that needs mpv's own log stream, which this app does
/// not read.
abstract final class PlaybackFailure {
  /// [message] and [cause] are the player's own words; [started] means the
  /// picture had shown before it stopped; [handOverOff] means the engine is not
  /// allowed to hand the video to a fallback player; [otherSources] means there
  /// is something else to pick.
  static ({String title, String why, String hint}) words(
    String message, {
    String? cause,
    bool started = false,
    bool handOverOff = false,
    bool otherSources = true,
  }) {
    final why = _why(message, cause);
    final decoder = _decoderTrouble(message);
    return (
      title: started ? 'Playback stopped' : "This link didn't play",
      why: why,
      hint: decoder && handOverOff
          ? 'Turn on the fallback player in Settings › Playback'
                '${otherSources ? ', or pick another source' : ''}'
          : (otherSources ? 'Pick another source' : ''),
    );
  }

  /// The three as one line, for places with room for one.
  static String line(({String title, String why, String hint}) w) => [
    '${w.title}${w.why.isEmpty ? '' : ': ${w.why}'}',
    if (w.hint.isNotEmpty) w.hint,
  ].join('. ');

  static bool _decoderTrouble(String message) {
    final m = message.toLowerCase();
    return m.contains('no decoder available') ||
        m.contains('decoder hang') ||
        m.contains('black screen detected') ||
        m.contains('mediacodec') ||
        m.contains('decoder init failed');
  }

  static String _why(String message, String? cause) {
    final m = message.toLowerCase();
    final codecs = codecsIn(message);
    final named = codecs.isEmpty ? '' : ' (${codecs.join(', ')})';
    final status = RegExp(
      r'(?:http(?: error)?|response code:?)\s*(\d{3})',
    ).firstMatch(m)?[1];

    if (cause == 'server-http-404' || status == '404' || status == '410') {
      return 'the server no longer has this file';
    }
    if (status == '401' || status == '403') {
      return 'the server refused it ($status)';
    }
    if (cause == 'server-http-429' || status == '429') {
      return 'the server is busy and kept asking to wait (429)';
    }
    if (cause == 'server-http-500' ||
        cause == 'server-http-503' ||
        (status != null && status.startsWith('5'))) {
      return 'the server is not answering${status == null ? '' : ' ($status)'}';
    }
    if (cause == 'player-init-failed') {
      return 'the player could not start on this device';
    }
    if (cause == 'audio-output-failed' ||
        m.contains('audio output initialization failed')) {
      return 'this device would not take the sound';
    }
    if (m.contains('video track present but no decoder available')) {
      return codecs.contains('Dolby Vision')
          ? 'this device has no Dolby Vision decoder, and this video has no '
                'HDR10 picture to fall back on'
          : 'this device has no decoder for this picture$named';
    }
    if (m.contains('audio track present but no decoder available')) {
      return 'this device has no decoder for this sound$named';
    }
    if (m.contains('decoder hang') || m.contains('black screen detected')) {
      return "this device's decoder took the video and showed nothing";
    }
    if (m.contains('video output initialization failed')) {
      return 'the picture could not be shown on this screen';
    }
    if (m.contains('unrecognized file format')) {
      return 'it is not a video file the player can read';
    }
    if (m.contains('no audio or video data played')) {
      return 'nothing in the file could be played';
    }
    if (m.contains('loading failed') ||
        m.contains('source error') ||
        m.contains('timeout') ||
        m.contains('timed out') ||
        m.contains('connection')) {
      return 'the link did not answer';
    }
    if (m.contains('stalled while buffering')) {
      return 'the link stopped sending';
    }
    if (m.contains('mediacodec') ||
        m.contains('decoder init failed') ||
        m.contains('codec')) {
      return 'this device could not decode it$named';
    }
    final own = scrub(message).trim();
    if (own.isEmpty || own == 'Playback error' || own == 'Unknown error') {
      return '';
    }
    return own.length > 110 ? '${own.substring(0, 110)}…' : own;
  }

  /// Codec names an engine's message mentions, at most two: "this device has no
  /// decoder for this picture (Dolby Vision)" comes from here.
  static List<String> codecsIn(String reason) {
    final out = <String>[];
    for (final match in RegExp(
      r'(?:audio|video)/[A-Za-z0-9.+\-]+(?:;profile=[a-z0-9]+)?',
    ).allMatches(reason)) {
      final name = _codecNames[match[0]!.toLowerCase()];
      if (name != null && !out.contains(name)) out.add(name);
    }
    return out.take(2).toList();
  }

  static const _codecNames = {
    'audio/true-hd': 'TrueHD',
    'audio/vnd.dts': 'DTS',
    'audio/vnd.dts.hd': 'DTS-HD',
    'audio/vnd.dts.hd;profile=lbr': 'DTS Express',
    'audio/vnd.dts.uhd;profile=p2': 'DTS:X',
    'audio/ac3': 'Dolby Digital',
    'audio/eac3': 'Dolby Digital Plus',
    'audio/eac3-joc': 'Dolby Atmos',
    'audio/ac4': 'AC-4',
    'audio/mp4a-latm': 'AAC',
    'audio/mpeg': 'MP3',
    'audio/mpeg-l2': 'MP2',
    'audio/flac': 'FLAC',
    'audio/opus': 'Opus',
    'audio/vorbis': 'Vorbis',
    'audio/alac': 'ALAC',
    'audio/raw': 'PCM',
    'video/hevc': 'HEVC',
    'video/avc': 'H.264',
    'video/dolby-vision': 'Dolby Vision',
    'video/av01': 'AV1',
    'video/x-vnd.on2.vp9': 'VP9',
    'video/x-vnd.on2.vp8': 'VP8',
    'video/mpeg2': 'MPEG-2',
    'video/mp4v-es': 'MPEG-4',
  };

  static final _address = RegExp(
    r'''[a-zA-Z][a-zA-Z0-9+.-]*://[^\s,;)\]}"']+''',
  );

  /// An engine message with every address cut down to its host: a failure text
  /// ends up in a log, a screenshot and a bug report, and a signed stream URL
  /// in any of those is a leak.
  static String scrub(String text) => text.replaceAllMapped(_address, (m) {
    final host = hostOf(m[0]!);
    return host.isEmpty ? '(address)' : host;
  });

  /// The host of [url] alone, or '' when it has none (a file on this device, a
  /// torrent).
  static String hostOf(String url) {
    final uri = Uri.tryParse(url.trim());
    if (uri == null) return '';
    return uri.host;
  }
}
