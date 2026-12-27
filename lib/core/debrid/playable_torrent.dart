import 'dart:async';

import 'package:flutter/services.dart';

import '../logging/app_logger.dart';
import '../models/video_source.dart';
import '../torrent/torrserver.dart';
import '../torrent/torrent_prefs.dart';
import '../torrent/torrent_service.dart';
import 'debrid_provider.dart';
import 'debrid_resolver.dart';
import 'debrid_result.dart';

class PlayableTorrentException implements Exception {
  const PlayableTorrentException(this.message);
  final String message;
  @override
  String toString() => message;
}

class PlayableTorrentResult {
  const PlayableTorrentResult({required this.source, this.localTorrentId});

  final VideoSource source;

  /// Non-null when playback is a local libtorrent HTTP stream that must be
  /// stopped with [TorrentService.stop].
  final String? localTorrentId;
}

/// Whether a failed / skipped debrid attempt should fall through to libtorrent.
bool shouldFallbackToLocal(DebridAttempt attempt, DebridMode mode) {
  if (attempt is DebridOk) return false;
  if (mode == DebridMode.always) return false;
  return true;
}

/// Shared magnet → playable HTTP source used by phone, TV Exo, and TV native.
class PlayableTorrent {
  PlayableTorrent({
    required this.debrid,
    required this.torrents,
    required this.torrentPrefs,
    this.torrServerOf,
  });

  final DebridResolver debrid;
  final TorrentService torrents;
  final TorrentPrefs torrentPrefs;

  /// Answers with a client when Settings › Torrents names a TorrServer, and
  /// null for the engine in this app. Read per magnet, not at boot, so an
  /// address typed into Settings is used by the very next source.
  final TorrServerClient? Function()? torrServerOf;

  /// Resolves [s] to an HTTP [VideoSource]. Throws [PlayableTorrentException]
  /// with a user-facing message on hard failure (Always mode, wifi-only, local
  /// torrent error).
  Future<PlayableTorrentResult> resolve(
    VideoSource s, {
    void Function(String? phase)? onPhase,
  }) async {
    final attempt = await debrid.resolve(s.url, onPhase: onPhase);
    if (attempt is DebridOk) {
      onPhase?.call(null);
      return PlayableTorrentResult(source: _httpSource(s, attempt.resolved));
    }
    if (!shouldFallbackToLocal(attempt, debrid.prefs.mode)) {
      onPhase?.call(null);
      final msg = attempt is DebridFailed
          ? attempt.error.message
          : "Couldn't resolve this torrent via debrid.";
      throw PlayableTorrentException(msg);
    }
    if (attempt is DebridFailed) {
      AppLogger.instance.log(
        'debrid prefer fallback (${attempt.error.kind.name}): '
        '${attempt.error.message}',
        level: 'W',
      );
    }
    return _startLocal(s, onPhase: onPhase);
  }

  Future<PlayableTorrentResult> _startLocal(
    VideoSource s, {
    void Function(String? phase)? onPhase,
  }) async {
    final server = torrServerOf?.call();
    if (server != null) return _startOnServer(server, s, onPhase: onPhase);
    onPhase?.call('Finding peers…');
    final sub = torrents.events().listen((p) {
      final txt = switch (p.state) {
        TorrentState.finding => 'Finding peers…',
        TorrentState.buffering =>
          'Buffering ${(p.bufferPct * 100).clamp(0, 100).toStringAsFixed(0)}%'
              '${p.peers > 0 ? ' · ${p.peers} peers' : ''}',
        TorrentState.ready => 'Starting…',
        TorrentState.error => 'Finding peers…',
      };
      onPhase?.call(txt);
    });
    try {
      final t = await torrents.startStream(
        s.url,
        allowMobileData: torrentPrefs.allowMobileData,
        fileIndex: s.torrentFileIndex,
      );
      await sub.cancel();
      onPhase?.call(null);
      return PlayableTorrentResult(
        source: VideoSource(
          url: t.localUrl,
          quality: s.quality,
          label: s.label,
          container: SourceContainer.mp4,
          kind: s.kind,
          audioLang: s.audioLang,
          subtitles: s.subtitles,
        ),
        localTorrentId: t.id,
      );
    } catch (e) {
      await sub.cancel();
      onPhase?.call(null);
      final msg = (e is PlatformException && e.code == 'wifi_only')
          ? 'Torrents are set to Wi-Fi only. Turn on mobile data for torrents '
                'in Settings › Torrents.'
          : "Couldn't stream this torrent — no peers or it timed out. "
                'Try another source.';
      throw PlayableTorrentException(msg);
    }
  }
}

/// TorrServer path: hand the magnet over, wait for its file list, and open the
/// server's own stream URL. Nothing local to stop afterwards — the server keeps
/// the torrent, which is the point of running one.
extension _ServerPlayback on PlayableTorrent {
  Future<PlayableTorrentResult> _startOnServer(
    TorrServerClient server,
    VideoSource s, {
    void Function(String? phase)? onPhase,
  }) async {
    onPhase?.call('Asking the server…');
    try {
      final url = await server.stream(
        s.url,
        onProgress: (progress, peers) {
          final pct = (progress * 100).clamp(0, 100).toStringAsFixed(0);
          onPhase?.call(peers > 0 ? 'Buffering $pct% · $peers peers' : null);
        },
      );
      onPhase?.call(null);
      return PlayableTorrentResult(
        source: VideoSource(
          url: url,
          quality: s.quality,
          label: s.label,
          container: SourceContainer.mp4,
          kind: s.kind,
          audioLang: s.audioLang,
          subtitles: s.subtitles,
        ),
      );
    } on TorrServerException catch (e) {
      onPhase?.call(null);
      throw PlayableTorrentException(
        "The TorrServer box couldn't start this torrent — ${e.message} "
        'Check its address in Settings › Torrents.',
      );
    } catch (_) {
      onPhase?.call(null);
      throw const PlayableTorrentException(
        "Couldn't reach the TorrServer box. Check that it is running and on "
        'the same network, in Settings › Torrents.',
      );
    }
  }
}

VideoSource _httpSource(VideoSource original, DebridResolved resolved) {
  final name = (resolved.filename ?? resolved.url).toLowerCase();
  final container = name.contains('.m3u8')
      ? SourceContainer.hls
      : SourceContainer.mp4;
  return VideoSource(
    url: resolved.url,
    quality: original.quality,
    label: original.label,
    container: container,
    kind: original.kind,
    audioLang: original.audioLang,
    subtitles: original.subtitles,
  );
}
