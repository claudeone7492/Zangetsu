import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../core/di/injector.dart';
import '../../core/models/media_item.dart';
import '../../core/playback/mpv_tuning.dart';
import '../../core/playback/playback_prefs.dart';
import '../../core/share/my_referral_code.dart';
import '../../core/share/trailer_share.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../core/trailer/trailer_service.dart';
import '../../core/ui/brand_loader.dart';

import '../../l10n/l10n.dart';

/// Fullscreen in-app trailer playback. Extracts a direct muxed stream for the
/// YouTube id (via [TrailerService.streamUrl]) and plays it natively with
/// media_kit — NO iframe, NO YouTube chrome (related videos / endscreen /
/// branding). Unmuted, with standard scrub/play-pause controls, a close
/// button, and a download button that saves the trailer itself instead of
/// handing the user off to YouTube. The id is resolved upstream by
/// [TrailerService] (AniList for anime, TMDB for movies/TV).
class TrailerScreen extends StatefulWidget {
  const TrailerScreen({
    super.key,
    required this.videoId,
    this.title,
    this.item,
  });
  final String videoId;

  /// Title the trailer belongs to, used only to name the saved file. Null
  /// falls back to the video id.
  final String? title;

  /// The title being trailed. Share needs it: the link the Detail pill shares
  /// is built from the item, not from a video id. Null hides the share action
  /// rather than sharing a link that cannot reopen anything.
  final MediaItem? item;

  @override
  State<TrailerScreen> createState() => _TrailerScreenState();
}

class _TrailerScreenState extends State<TrailerScreen> {
  final Player _player = Player();
  late final VideoController _controller = VideoController(_player);

  // null = resolving; true = a stream is open; false = extraction failed.
  bool? _resolved;

  /// Every direct stream was refused, so the official player is used instead.
  /// It is the only path left when YouTube walls the visitor: the embedded
  /// player authenticates itself, which is exactly what extracting raw URLs
  /// cannot do without a PO token.
  bool _embed = false;

  /// The muxed progressive stream, kept so the download button has a single
  /// file to save. HD playback is video+audio as two streams, so a HD session
  /// asks [TrailerService] for the muxed cut when the button is pressed.
  String? _muxedUrl;

  /// 0..1 while a saved copy is in flight; null when idle.
  double? _saveProgress;
  String? _savedPath;

  @override
  void initState() {
    super.initState();
    _resolveAndOpen();
  }

  Future<void> _resolveAndOpen() async {
    // Tune the stream before the first open. Without this the player runs on
    // mpv's stock values — 1s of read-ahead, a 3s hold on every underrun — so a
    // muxed cut that arrives at roughly realtime froze for seconds at a time,
    // over and over. Same tuning the film player gets, same cache presets.
    await applyStreamingTuning(_player.platform, sl<PlaybackPrefs>());
    if (!mounted) return;
    final svc = sl<TrailerService>();
    final wantsHd = sl<PlaybackPrefs>().trailerHd;
    // YouTube's app clients serve the picture and the sound as two files, so
    // the trailer opens the video track and attaches the audio one. Asking for
    // a single muxed file is what used to fail here on nearly every video.
    var stream = await svc.stream(widget.videoId, hd: wantsHd);
    if (!mounted) return;
    if (stream == null && wantsHd) {
      stream = await svc.stream(widget.videoId);
      if (!mounted) return;
    }
    if (stream == null) {
      setState(() => _resolved = false);
      return;
    }
    _muxedUrl = stream.muxed;
    if (await _open(stream)) return;
    if (!mounted) return;
    // A tall adaptive track is throttled often enough that a stall is normal,
    // not fatal: drop to the lightest one and play the trailer anyway.
    final light = (stream.height ?? 0) > 480
        ? await svc.stream(widget.videoId)
        : null;
    if (!mounted) return;
    if (light != null && await _open(light)) return;
    if (!mounted) return;
    setState(() {
      _resolved = false;
      _embed = true;
    });
  }

  /// Opens [stream] and waits for *real* playback (the position advancing)
  /// within a deadline. Returns true when the trailer is actually running.
  ///
  /// The wait is what makes a throttled adaptive track survivable: it stalls
  /// silently rather than erroring, so the only signal that it is not going to
  /// play is the position never leaving zero.
  Future<bool> _open(TrailerStream stream) async {
    try {
      Future<void> setup() async {
        final p = _player.platform;
        if (p is NativePlayer) {
          // These URLs belong to one client identity; asking for them without
          // it is what made googlevideo answer 403 to the player itself.
          final ua = stream.userAgent;
          if (ua != null && ua.isNotEmpty) {
            try {
              await p.command(['set', 'user-agent', ua]);
            } catch (_) {
              /* the default UA often still works */
            }
          }
          try {
            await p.command([
              'set',
              'http-header-fields',
              'Referer: https://www.youtube.com/',
            ]);
          } catch (_) {
            /* optional */
          }
        }
        // An HLS playlist carries picture and sound together and needs the
        // identity headers on every segment request, which is what
        // `httpHeaders` on the media does.
        await _player.open(
          Media(stream.video, httpHeaders: stream.hls ? stream.httpHeaders : null),
        ); // unmuted, autoplay
        final audio = stream.audio;
        if (!stream.hls &&
            audio != null &&
            audio.isNotEmpty &&
            p is NativePlayer) {
          // mpv: the audio-only stream becomes an external track.
          try {
            await p.command(['audio-add', audio, 'select']);
          } catch (_) {
            /* no audio is better than no trailer */
          }
        }
        await _player.stream.position.firstWhere((pos) => pos > Duration.zero);
      }

      await setup().timeout(const Duration(seconds: 10));
      if (!mounted) return true;
      setState(() => _resolved = true);
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Saves the trailer as an MP4 under the same folder the download manager
  /// uses for episodes (`<documents>/Zangetsu/<title>/`), so it sits with the
  /// rest of the offline library.
  ///
  /// Saving needs one file, and the clients that play trailers serve separate
  /// picture and sound tracks, so this asks for a progressive file specifically.
  /// When YouTube has none to give, nothing is written and the share action
  /// sends the link instead — see [TrailerService.muxedUrl].
  ///
  /// Returns the saved path, or null on failure. [announce] is off when the
  /// caller is about to open the share sheet, which is already feedback —
  /// a "saved" snackbar underneath it would fire and vanish unseen.
  Future<String?> _saveTrailer({bool announce = true}) async {
    if (_saveProgress != null) return null;
    final already = _savedPath;
    if (already != null) return already;
    setState(() => _saveProgress = 0);
    try {
      var url = _muxedUrl;
      if (url == null || url.isEmpty) {
        url = await sl<TrailerService>().muxedUrl(widget.videoId);
        _muxedUrl = url;
      }
      if (url == null || url.isEmpty) throw StateError('no stream');
      final docs = await getApplicationDocumentsDirectory();
      final safe = _safeName(widget.title ?? widget.videoId);
      final dir = Directory('${docs.path}/Zangetsu/$safe');
      await dir.create(recursive: true);
      final path = '${dir.path}/${safe}_Trailer.mp4';
      await Dio().download(
        url,
        path,
        onReceiveProgress: (got, total) {
          if (!mounted) return;
          setState(() {
            _saveProgress = total > 0 ? got / total : 0;
          });
        },
      );
      if (!mounted) return null;
      setState(() {
        _saveProgress = null;
        _savedPath = path;
      });
      if (announce) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.savedToDownloadsZangetsu)),
        );
      }
      return path;
    } catch (_) {
      if (!mounted) return null;
      setState(() => _saveProgress = null);
      if (announce) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.downloadFailedCheckConnection)),
        );
      }
      return null;
    }
  }

  /// The trailer's own share action, deliberately unlike the Detail pill's:
  /// that one sends the link alone, this one sends the trailer itself with the
  /// same link as its caption, so a recipient can watch without opening
  /// anything and can still tap through to the title. The download has to
  /// finish first — a half-written MP4 arrives as an empty attachment — and a
  /// save that fails falls back to sharing just the link rather than ending on
  /// an error with nothing shared.
  Future<void> _shareTrailer() async {
    final item = widget.item;
    if (item == null) return;
    final path = await _saveTrailer(announce: false);
    if (!mounted) return;
    if (path == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.trailerShareLinkOnly)),
      );
    }
    final referral = await MyReferralCode.current();
    await SharePlus.instance.share(
      trailerShareParams(item: item, path: path, referral: referral),
    );
  }

  /// Same character rules the download manager applies to show folders.
  static String _safeName(String raw) {
    final cleaned = raw
        .replaceAll(RegExp(r'[\\/:*?"<>|]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    return cleaned.isEmpty ? 'Trailer' : cleaned;
  }

  @override
  void dispose() {
    _player.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Stack(
          children: [
            Center(child: _content()),
            // Close button over the top-left.
            Positioned(
              top: 4,
              left: 4,
              child: Material(
                color: Colors.black.withValues(alpha: 0.45),
                shape: const CircleBorder(),
                child: IconButton(
                  icon: const Icon(
                    Icons.close_rounded,
                    color: AppColors.textPrimary,
                  ),
                  tooltip: context.l10n.close,
                  onPressed: () => Navigator.of(context).maybePop(),
                ),
              ),
            ),
            // Share + save over the top-right, in that order: send it, then
            // keep it. Only once the stream is open — there is nothing to save
            // or send while it is still resolving, and the failure body has its
            // own close action.
            if (_resolved == true)
              Positioned(
                top: 4,
                right: 4,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (widget.item != null) ...[
                      _headerCircle(child: _shareButton()),
                      const SizedBox(width: 4),
                    ],
                    _headerCircle(child: _saveButton()),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _headerCircle({required Widget child}) => Material(
    color: Colors.black.withValues(alpha: 0.45),
    shape: const CircleBorder(),
    child: child,
  );

  /// Shares the trailer file, not just a link — disabled while a save is
  /// already running so a double tap cannot queue two.
  Widget _shareButton() => IconButton(
    icon: const Icon(Icons.ios_share_rounded, color: AppColors.textPrimary),
    tooltip: context.l10n.shareTrailer,
    onPressed: _saveProgress == null ? _shareTrailer : null,
  );

  Widget _saveButton() {
    if (_saveProgress != null) {
      return SizedBox(
        width: 48,
        height: 48,
        child: Center(
          child: SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(
              value: _saveProgress == 0 ? null : _saveProgress,
              strokeWidth: 2,
              color: AppColors.textPrimary,
            ),
          ),
        ),
      );
    }
    final done = _savedPath != null;
    return IconButton(
      icon: Icon(
        done ? Icons.download_done_rounded : Icons.download_rounded,
        color: done ? AppColors.accent : AppColors.textPrimary,
      ),
      tooltip: done ? context.l10n.saved : context.l10n.downloadTrailer,
      onPressed: done ? null : _saveTrailer,
    );
  }

  Widget _content() {
    switch (_resolved) {
      case null:
        return BrandLoader(label: context.l10n.loadingTrailer);
      case false:
        if (_embed) {
          return AspectRatio(
            aspectRatio: 16 / 9,
            child: _EmbeddedTrailer(videoId: widget.videoId),
          );
        }
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.movie_filter_outlined,
              color: AppColors.textSecondary,
              size: 40,
            ),
            const SizedBox(height: 12),
            Text(context.l10n.trailerUnavailable, style: AppText.body),
            const SizedBox(height: 16),
            TextButton(
              onPressed: () => Navigator.of(context).maybePop(),
              child: Text(context.l10n.close),
            ),
          ],
        );
      case true:
        // Standard adaptive controls (scrub / play-pause) over a 16:9 stage;
        // landscape-friendly. NO YouTube chrome.
        return AspectRatio(
          aspectRatio: 16 / 9,
          child: Video(
            controller: _controller,
            controls: AdaptiveVideoControls,
            fit: BoxFit.contain,
          ),
        );
    }
  }
}

/// The official embedded player, used when YouTube refuses every direct stream.
///
/// Extracting raw URLs is what gives this screen its controls and its download
/// button, but the URLs only work while the identity that requested them is in
/// good standing with YouTube. When it is not — no PO token, a walled visitor —
/// the embed is the one path that still plays: it is the same player
/// youtube.com hands out, so it authenticates itself.
class _EmbeddedTrailer extends StatefulWidget {
  const _EmbeddedTrailer({required this.videoId});

  final String videoId;

  @override
  State<_EmbeddedTrailer> createState() => _EmbeddedTrailerState();
}

class _EmbeddedTrailerState extends State<_EmbeddedTrailer> {
  late final WebViewController _controller = WebViewController()
    ..setJavaScriptMode(JavaScriptMode.unrestricted)
    ..setBackgroundColor(const Color(0xFF000000))
    ..loadRequest(
      Uri.parse(
        'https://www.youtube.com/embed/${widget.videoId}'
        '?autoplay=1&playsinline=1&rel=0&modestbranding=1',
      ),
    );

  @override
  Widget build(BuildContext context) => WebViewWidget(controller: _controller);
}
