import 'package:flutter/material.dart';

import '../../core/music/music_library.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../l10n/l10n.dart';
import 'music_ui.dart';

/// Songs played on this device, newest first — VyseTV's `MusicHistoryPage`.
class MusicHistoryScreen extends StatelessWidget {
  const MusicHistoryScreen({super.key});

  static Route<void> route() =>
      MaterialPageRoute(builder: (_) => const MusicHistoryScreen());

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        backgroundColor: AppColors.bg,
        title: Text(context.l10n.history, style: AppText.title),
        actions: [
          ValueListenableBuilder(
            valueListenable: MusicLibrary.history,
            builder: (context, list, _) => list.isEmpty
                ? const SizedBox.shrink()
                : IconButton(
                    tooltip: 'Clear history',
                    icon: const Icon(Icons.delete_outline_rounded),
                    onPressed: MusicLibrary.clearHistory,
                  ),
          ),
        ],
      ),
      body: ValueListenableBuilder(
        valueListenable: MusicLibrary.history,
        builder: (context, list, _) {
          final tracks = [for (final h in list) h.track];
          if (tracks.isEmpty) {
            return EmptyNote(
              icon: Icons.history_rounded,
              title: 'Nothing played yet',
              body: 'Songs you start show up here, newest first.',
            );
          }
          return ListView(
            padding: const EdgeInsets.only(bottom: 24),
            children: [
              MusicHero(
                title: 'Recently played',
                coverUrl: tracks.first.coverUrl,
                subtitle: '${songCount(tracks.length)} · on this device',
                actions: collectionActions(context, tracks),
              ),
              for (var i = 0; i < tracks.length; i++)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  child: SongRow(
                    track: tracks[i],
                    number: i + 1,
                    subtitle: tracks[i].artist,
                    onTap: () => playTracks(context, tracks, start: i),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
