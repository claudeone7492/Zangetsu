import 'package:flutter/material.dart';

import '../../core/music/music_library.dart';
import '../../core/music/music_track.dart';
import '../../core/music/yt_music.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../l10n/l10n.dart';
import 'music_focus.dart';
import 'music_playlist_screen.dart';

/// Paste a YouTube or YouTube Music playlist link (or a bare playlist id) and
/// keep every song of it as one of your playlists.
///
/// The engine has had [YtMusic.wholePlaylist] — every page, up to YouTube's
/// 5,000-song ceiling — since the port, and [MusicLibrary.createPlaylist]
/// accepts the songs directly; nothing in the app ever called either.
class MusicPlaylistImportScreen extends StatefulWidget {
  const MusicPlaylistImportScreen({super.key, this.loader, this.onKeep});

  /// Injected in tests so no request leaves the phone.
  final Future<YtPlaylist> Function(String id)? loader;
  final String Function(String name, List<MusicTrack> tracks)? onKeep;

  static Route<void> route() =>
      MaterialPageRoute(builder: (_) => const MusicPlaylistImportScreen());

  @override
  State<MusicPlaylistImportScreen> createState() =>
      _MusicPlaylistImportScreenState();
}

class _MusicPlaylistImportScreenState extends State<MusicPlaylistImportScreen> {
  final _link = TextEditingController();
  YtPlaylist? _list;
  List<MusicTrack> _tracks = const [];
  bool _busy = false;
  String? _error;
  int _run = 0;

  @override
  void dispose() {
    _link.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final parsed = YtListLink.parse(_link.text);
    if (parsed == null) {
      setState(() => _error = context.l10n.musicPlaylistHint);
      return;
    }
    final run = ++_run;
    setState(() {
      _busy = true;
      _error = null;
      _list = null;
      _tracks = const [];
    });
    try {
      final loader =
          widget.loader ?? (id) => YtMusic.instance.wholePlaylist(id);
      final list = await loader(parsed.id);
      if (!mounted || run != _run) return;
      setState(() {
        _busy = false;
        _list = list;
        _tracks = ytTracks(list.tracks);
      });
    } on YtPlaylistUnavailable catch (e) {
      if (!mounted || run != _run) return;
      setState(() {
        _busy = false;
        _error = e.message;
      });
    } on YtMusicError catch (e) {
      if (!mounted || run != _run) return;
      setState(() {
        _busy = false;
        _error = e.message;
      });
    }
  }

  Future<void> _keep() async {
    final list = _list;
    if (list == null) return;
    final keep =
        widget.onKeep ??
        (name, tracks) =>
            MusicLibrary.createPlaylist(name, tracks: tracks);
    final id = keep(list.title.isEmpty ? 'Playlist' : list.title, _tracks);
    if (!mounted) return;
    Navigator.of(context).pushReplacement(MusicPlaylistScreen.route(id));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.defaultBg,
      appBar: AppBar(
        backgroundColor: AppColors.defaultBg,
        title: Text(context.l10n.musicImportPlaylist, style: AppText.title),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: _link,
            autofocus: widget.loader == null,
            textInputAction: TextInputAction.go,
            onSubmitted: (_) => _load(),
            decoration: InputDecoration(
              hintText: context.l10n.musicPlaylistHint,
              border: const OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              FilledButton(
                onPressed: _busy ? null : _load,
                child: Text(context.l10n.musicPlaylistLoad),
              ),
              const SizedBox(width: 12),
              if (_busy)
                const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
            ],
          ),
          if (_error != null) ...[
            const SizedBox(height: 16),
            Text(_error!, style: AppText.caption),
          ],
          if (_list != null) ...[
            const SizedBox(height: 20),
            Text(_list!.title, style: AppText.title),
            if (_list!.author.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(_list!.author, style: AppText.caption),
              ),
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text('${_tracks.length}', style: AppText.caption),
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: _keep,
              icon: const Icon(Icons.library_add_rounded),
              label: Text(context.l10n.musicPlaylistKeep),
            ),
            const SizedBox(height: 8),
            for (final t in _tracks.take(50))
              MusicTap(
                onTap: () {},
                label: t.title,
                child: ListTile(
                  dense: true,
                  title: Text(
                    t.title,
                    style: AppText.body,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  subtitle: Text(
                    t.artist,
                    style: AppText.caption,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }
}
