import 'package:equatable/equatable.dart';

import '../../../core/music/music_track.dart';

/// One song, where it is, and who put it there.
///
/// This is the `music_state` broadcast: the host sends it on every change and
/// on a slow beat, and a guest reads it to open the same song at the same
/// second. It carries the whole track rather than an id so a guest with no
/// account or cache can still draw the artwork and the title while the audio
/// resolves.
class PartyMusicState extends Equatable {
  const PartyMusicState({
    required this.from,
    required this.hostName,
    required this.trackId,
    required this.title,
    required this.artist,
    this.album = '',
    this.cover = '',
    this.durationSeconds = 0,
    required this.positionMs,
    required this.playing,
    this.rate = 1.0,
    required this.updatedAt,
  });

  /// Who sent it, so a sender can ignore its own echo.
  final String from;
  final String hostName;
  final String trackId;
  final String title;
  final String artist;
  final String album;
  final String cover;
  final int durationSeconds;
  final int positionMs;
  final bool playing;
  final double rate;

  /// Epoch milliseconds the position belongs to.
  final int updatedAt;

  /// Where the song is now, allowing for the beat's age. A paused room does not
  /// move, and a room playing at 1.25x has moved a quarter further than the
  /// wall clock since the beat.
  Duration positionAt(DateTime now) {
    final base = Duration(milliseconds: positionMs);
    if (!playing) return base;
    final age = now.millisecondsSinceEpoch - updatedAt;
    if (age <= 0) return base;
    return base + Duration(milliseconds: (age * rate).round());
  }

  /// How far this device is from the room right now, or zero when there is
  /// nothing to compare — a different song is handled by opening it, not by
  /// seeking inside it.
  Duration driftFrom(Duration local, DateTime now) {
    final delta = positionAt(now) - local;
    return delta.isNegative ? -delta : delta;
  }

  MusicTrack toTrack() => MusicTrack(
    id: trackId,
    title: title,
    artist: artist,
    album: album.isEmpty ? 'Single' : album,
    coverUrl: cover,
    durationSeconds: durationSeconds,
  );

  Map<String, dynamic> toMap() => {
    'from': from,
    'hostName': hostName,
    'trackId': trackId,
    'title': title,
    'artist': artist,
    'album': album,
    'cover': cover,
    'durationSeconds': durationSeconds,
    'positionMs': positionMs,
    'playing': playing,
    'rate': rate,
    'updatedAt': updatedAt,
  };

  static PartyMusicState fromMap(Map<dynamic, dynamic> m) => PartyMusicState(
    from: '${m['from'] ?? ''}',
    hostName: '${m['hostName'] ?? ''}',
    trackId: '${m['trackId'] ?? ''}',
    title: '${m['title'] ?? ''}',
    artist: '${m['artist'] ?? ''}',
    album: '${m['album'] ?? ''}',
    cover: '${m['cover'] ?? ''}',
    durationSeconds: (m['durationSeconds'] as num?)?.toInt() ?? 0,
    positionMs: (m['positionMs'] as num?)?.toInt() ?? 0,
    playing: m['playing'] == true,
    rate: (m['rate'] as num?)?.toDouble() ?? 1.0,
    updatedAt: (m['updatedAt'] as num?)?.toInt() ?? 0,
  );

  PartyMusicState copyWith({
    String? from,
    String? hostName,
    int? positionMs,
    bool? playing,
    double? rate,
    int? updatedAt,
  }) => PartyMusicState(
    from: from ?? this.from,
    hostName: hostName ?? this.hostName,
    trackId: trackId,
    title: title,
    artist: artist,
    album: album,
    cover: cover,
    durationSeconds: durationSeconds,
    positionMs: positionMs ?? this.positionMs,
    playing: playing ?? this.playing,
    rate: rate ?? this.rate,
    updatedAt: updatedAt ?? this.updatedAt,
  );

  /// Whether [other] is the same song, regardless of where it is.
  bool sameTrack(PartyMusicState? other) =>
      other != null && other.trackId == trackId;

  @override
  List<Object?> get props => [
    from,
    hostName,
    trackId,
    title,
    artist,
    album,
    cover,
    durationSeconds,
    positionMs,
    playing,
    rate,
    updatedAt,
  ];
}
