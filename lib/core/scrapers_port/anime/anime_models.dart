import '../port_subtitles.dart' show SubtitleTrack;

/// Vendored from VyseTV's `StreamSource` (data/sources/sources.dart): what an
/// anime server hands back for one episode. The adapter maps it onto the app's
/// `VideoSource`; nothing else here uses it.
class StreamSource {
  const StreamSource({
    required this.url,
    required this.server,
    required this.quality,
    required this.referrer,
    required this.userAgent,
    this.headers = const {},
    this.hls = true,
    this.audio,
    this.qualities = const [],
    this.playsUrlFirst = false,
    this.subtitles = const [],
    this.thumbsVtt,
  });

  /// Caption files that come with this very stream.
  final List<SubtitleTrack> subtitles;
  final String? thumbsVtt;

  /// The master playlist when the server has one, otherwise the best single
  /// stream.
  final String url;

  /// Separate streams per quality, best first, for servers without a master.
  final List<({String label, String url})> qualities;

  /// Of [qualities], [url] is the one to start on.
  final bool playsUrlFirst;

  final String server;

  /// Set when the server carries dubbed audio.
  final String? audio;
  final String quality;
  final String referrer;
  final String userAgent;
  final Map<String, String> headers;
  final bool hls;
}

/// VyseTV's skip markers (data/playback/intro_db.dart), which its anime
/// servers attach per episode. Only the shape the servers build is kept.
class Segment {
  const Segment(this.kind, this.start, this.end);
  final SegmentKind kind;
  final Duration start;

  /// Null when it runs to the end of the video.
  final Duration? end;
}

enum SegmentKind { intro, recap, preview, credits }

/// VyseTV's persisted-setting wrapper, cut down to a value.
class Setting<T> {
  const Setting(this._value);
  final T _value;
  T get value => _value;
}

/// `AppSettings.userSourcesOnly` (a VyseTV preference: ask only the sources the
/// user added). Stays off: this app's own source switches do that job.
abstract final class AppSettings {
  static const userSourcesOnly = Setting<bool>(false);
}
