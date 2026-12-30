import 'package:flutter/material.dart';

import '../../core/music/music_library.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../l10n/l10n.dart';
import 'music_ui.dart';

/// Everything you have hearted, in the order you hearted it.
///
/// VyseTV's `LikedSongsPage`; the engine has kept `MusicLibrary.likes` all
/// along, but with no page in front of it a like was a write nothing read.
class MusicLikedScreen extends StatelessWidget {
  const MusicLikedScreen({super.key});

  static Route<void> route() =>
      MaterialPageRoute(builder: (_) => const MusicLikedScreen());

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        backgroundColor: AppColors.bg,
        title: Text(context.l10n.music, style: AppText.title),
      ),
      body: ListenableBuilder(
        listenable: MusicLibrary.changes,
        builder: (context, _) {
          final likes = MusicLibrary.likes;
          final tracks = [for (final l in likes) l.track];
          if (tracks.isEmpty) {
            return EmptyNote(
              icon: Icons.favorite_border_rounded,
              title: 'No liked songs yet',
              body: 'Tap the heart on any song and it lands here.',
            );
          }
          return ListView(
            padding: const EdgeInsets.only(bottom: 24),
            children: [
              MusicHero(
                title: 'Liked songs',
                coverUrl: '',
                subtitle: '${songCount(tracks.length)} · your library',
                meta: totalTime(tracks.fold(0, (s, t) => s + t.durationSeconds)),
                actions: collectionActions(context, tracks),
              ),
              for (var i = 0; i < tracks.length; i++)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  child: SongRow(
                    track: tracks[i],
                    number: i + 1,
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
