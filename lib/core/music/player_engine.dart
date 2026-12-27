import 'package:media_kit/media_kit.dart' as mk;

/// Audio playback adapter over Zangetsu's media_kit build.
///
/// The ported music module was written against VyseTV's own mpv player, whose
/// surface differs from media_kit's in three places: it resolves an audio-only
/// core, it exposes `streams.fileLoaded` / `fileLoadFailed`, and it reports
/// errors and log lines as objects with named fields. This shim keeps those
/// shapes so `music_player.dart` stays verbatim.
enum PlayerLogLevel { fatal, error, warn, info, debug, trace }

class PlayerError {
  const PlayerError(this.message, this.cause);

  final String message;
  final String? cause;
}

class PlayerLogLine {
  const PlayerLogLine(this.level, this.prefix, this.text);

  final PlayerLogLevel level;
  final String prefix;
  final String text;
}

class PlayerStreams {
  PlayerStreams(this._player);

  final mk.Player _player;

  Stream<bool> get playing => _player.stream.playing;
  Stream<bool> get buffering => _player.stream.buffering;
  Stream<Duration> get position => _player.stream.position;
  Stream<Duration> get duration => _player.stream.duration;
  Stream<bool> get completed => _player.stream.completed;

  Stream<PlayerError> get error =>
      _player.stream.error.map((e) => PlayerError(e, null));

  /// Fires once a media file has been opened and its duration is known.
  Stream<void> get fileLoaded =>
      _player.stream.duration.where((d) => d > Duration.zero).map((_) {});

  Stream<void> get fileLoadFailed => _player.stream.error.map((_) {});

  Stream<PlayerLogLine> get log => _player.stream.log.map(
    (l) => PlayerLogLine(_levelOf(l.level), l.prefix, l.text),
  );

  static PlayerLogLevel _levelOf(String level) => switch (level) {
    'fatal' => PlayerLogLevel.fatal,
    'error' => PlayerLogLevel.error,
    'warn' => PlayerLogLevel.warn,
    'info' => PlayerLogLevel.info,
    'debug' => PlayerLogLevel.debug,
    _ => PlayerLogLevel.trace,
  };
}

class Media extends mk.Media {
  Media(super.uri, {Map<String, String>? headers, super.start})
    : super(httpHeaders: headers);
}

/// Composition, not inheritance: media_kit's `Player` already has a deprecated
/// `streams` member whose type cannot be overridden.
class Player {
  Player.audio()
    : _player = mk.Player(
        configuration: const mk.PlayerConfiguration(libass: false),
      );

  final mk.Player _player;

  PlayerStreams? _streams;

  PlayerStreams get streams => _streams ??= PlayerStreams(_player);

  Future<void> open(Media media) => _player.open(media);

  Future<void> play() => _player.play();

  Future<void> pause() => _player.pause();

  Future<void> playOrPause() => _player.playOrPause();

  Future<void> stop() => _player.stop();

  Future<void> seek(Duration position) => _player.seek(position);

  Future<void> setRate(double rate) => _player.setRate(rate);

  Future<void> setVolume(double volume) => _player.setVolume(volume);

  Future<void> dispose() => _player.dispose();

  /// VyseTV raised mpv's log level per song; media_kit fixes it at creation.
  Future<void> setLogLevel(String level) async {}
}
