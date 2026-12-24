library;

/// The libavformat network options the app hands mpv, in one place.
///
/// They used to be written in two spots — a global set at player-config time
/// and a per-open set that only covered some of them — so the value that
/// reached the stream layer depended on which source happened to open first.
/// These are pure functions so the exact strings are unit-testable.

const String _fakeExtensions = 'extension_picky=0,allowed_extensions=ALL';

/// Protocol whitelist for a master playlist rewritten to a local file: FFmpeg
/// clamps a `file` input to `file,crypto,data` and then refuses the https
/// renditions named inside it. mpv splits this option on commas, so a value
/// that itself contains commas needs the `%n%` length escape.
const String _localWhitelist = ',protocol_whitelist=%35%'
    'file,crypto,data,http,https,tcp,tls';

/// `demuxer-lavf-o` — options for what the *demuxer* fetches itself.
///
/// [strictTransport] adds `http_persistent=0` — a fresh connection per
/// segment, the remedy for anti-leech CDNs that break FFmpeg's keepalive
/// ("keepalive request failed … Invalid argument", then "parse_playlist error
/// Invalid data"). It costs a TCP+TLS handshake per segment, so it is switched
/// on per host only after a normal attempt failed to start (see
/// `PlayerController._onPlaybackError`) rather than for every HLS source.
String demuxerLavfOptions({
  bool localPlaylist = false,
  bool strictTransport = false,
}) {
  final out = StringBuffer(_fakeExtensions);
  if (strictTransport) out.write(',http_persistent=0');
  out.write(',analyzeduration=2000000'); // cap the pre-play probe at 2s
  if (localPlaylist) out.write(_localWhitelist);
  return out.toString();
}

/// `stream-lavf-o` — options for the outer URL mpv opens.
///
/// Reconnect is a progressive-file remedy: file hosts drop the connection
/// after a range-request seek (resume / scrub) and playback would sit at the
/// seek point forever. Two FFmpeg switches are deliberately NOT used:
///
///  * `reconnect_streamed=1` / `reconnect_at_eof=1` treat a body that ended as
///    a broken stream, so every "end of read" on a VOD re-dials (the host is
///    asked for the file again from the start) — and waits
///    `reconnect_delay_max` first. That is a stall of several seconds,
///    repeating for as long as the film plays.
///  * an unbounded `reconnect_delay_total_max` keeps that loop alive forever
///    instead of letting mpv report an error so the app can fail over.
///
/// HLS gets no reconnect at all: each segment is its own request, so a drop is
/// already retried by the HLS demuxer, and a reconnect on the playlist stream
/// only re-reads a playlist mpv has already parsed. They are written out
/// explicitly (`=0`) rather than left unset, so a string the player still
/// carries from a previous source cannot survive the open.
String streamLavfOptions({required bool hls}) => hls
    ? 'reconnect=0,reconnect_streamed=0,reconnect_at_eof=0,'
        'reconnect_on_network_error=0'
    : 'reconnect=1,reconnect_on_network_error=1,'
        'reconnect_delay=1,reconnect_delay_max=2,reconnect_delay_total_max=10';
