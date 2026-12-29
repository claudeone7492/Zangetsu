import 'package:flutter/material.dart';

import '../../core/di/injector.dart';
import '../../core/models/episode.dart';
import '../../core/models/video_source.dart';
import '../../core/playback/resume_store.dart';
import '../../core/telegram/telegram_source.dart';
import '../../l10n/l10n.dart';
import '../player/player_screen.dart';

/// Plays one Telegram item in the app's own player.
///
/// VyseTV calls this `playTelegramVideo`; the player, resume store and episode
/// shape are this app's, so what is carried is the behaviour: the post's title
/// or a localised fallback, its thumbnail as the cover, and a resume entry keyed
/// by the stream URL so reopening the post continues where it stopped.
Future<void> openTelegramVideo(
  BuildContext context,
  TelegramStream stream, {
  String? title,
}) async {
  final name = (title ?? stream.title).trim().isEmpty
      ? context.l10n.telegramVideoFallback
      : (title ?? stream.title).trim();
  final source = VideoSource(url: stream.url, container: stream.container);
  final episode = Episode(
    id: 'telegram:${stream.url}',
    title: name,
    number: 1,
    url: stream.url,
    thumbnail: stream.thumbnailUrl,
  );
  await Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => PlayerScreen(
        sourceId: 'telegram',
        resume: sl<ResumeStore>(),
        resolveSources: (url) async => [source],
        episodes: [episode],
        initialSource: source,
        showTitle: name,
        cover: stream.thumbnailUrl,
      ),
    ),
  );
}
