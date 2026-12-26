import 'package:flutter/material.dart';

import '../../core/music/music_player.dart';
import '../../core/music/music_service.dart';
import '../../core/music/music_track.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../l10n/l10n.dart';

/// Browse the music the engine already knows how to play.
///
/// The engine (search, library, downloads, queue, party sync) has been in the
/// tree with no screen in front of it, so none of it was reachable from
/// anywhere a viewer could go. This is the thinnest surface that makes it real:
/// one search field, the tracks it returns, and a tap that starts a queue.
/// Albums, artists, lyrics and offline downloads are engine features waiting for
/// their own screens, not for this one to grow.
class MusicScreen extends StatefulWidget {
  const MusicScreen({super.key, this.search});

  /// Injected so a test can answer without a network, and so the screen never
  /// reaches into a singleton it does not own.
  final Future<MusicSearchData> Function(String query)? search;

  static Route<void> route() =>
      MaterialPageRoute(builder: (_) => const MusicScreen());

  @override
  State<MusicScreen> createState() => _MusicScreenState();
}

class _MusicScreenState extends State<MusicScreen> {
  final _query = TextEditingController();

  List<MusicTrack> _tracks = const [];
  bool _busy = false;
  bool _asked = false;

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  Future<void> _run() async {
    final term = _query.text.trim();
    if (term.isEmpty) return;
    setState(() {
      _busy = true;
      _asked = true;
    });
    final search = widget.search ?? MusicService.instance.searchFull;
    MusicSearchData data;
    try {
      data = await search(term);
    } catch (_) {
      // A search that throws is, from here, a search that found nothing.
      data = MusicSearchData.empty;
    }
    if (!mounted) return;
    setState(() {
      _tracks = data.tracks;
      _busy = false;
    });
  }

  Future<void> _play(int index) =>
      MusicPlayer.instance.playQueue(_tracks, start: index);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.defaultBg,
      appBar: AppBar(
        backgroundColor: AppColors.defaultBg,
        title: Row(
          children: [
            const Icon(Icons.music_note_rounded, size: 20),
            const SizedBox(width: 8),
            Text(context.l10n.search, style: AppText.title),
          ],
        ),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: TextField(
              controller: _query,
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => _run(),
              style: AppText.body,
              decoration: InputDecoration(
                hintText: context.l10n.search,
                prefixIcon: const Icon(Icons.search_rounded, size: 20),
              ),
            ),
          ),
          if (_busy)
            const Padding(
              padding: EdgeInsets.all(24),
              child: CircularProgressIndicator(),
            )
          else if (_asked && _tracks.isEmpty)
            Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                context.l10n.noResults,
                style: AppText.caption,
                textAlign: TextAlign.center,
              ),
            )
          else
            Expanded(
              child: ListView.builder(
                itemCount: _tracks.length,
                itemBuilder: (context, i) {
                  final track = _tracks[i];
                  return ListTile(
                    leading: track.coverUrl.isEmpty
                        ? const Icon(Icons.music_note_rounded)
                        : Image.network(
                            track.coverUrl,
                            width: 44,
                            height: 44,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) =>
                                const Icon(Icons.music_note_rounded),
                          ),
                    title: Text(track.title, style: AppText.body),
                    subtitle: Text(track.artist, style: AppText.caption),
                    trailing: Text(
                      _duration(track.durationSeconds),
                      style: AppText.caption,
                    ),
                    onTap: () => _play(i),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }

  static String _duration(int seconds) {
    final m = seconds ~/ 60;
    final s = seconds % 60;
    return '$m:${s.toString().padLeft(2, '0')}';
  }
}
