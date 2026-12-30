import 'package:flutter/material.dart';

import '../../core/music/music_service.dart';
import '../../core/music/music_track.dart';
import '../../core/music/yt_music.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../l10n/l10n.dart';
import 'music_artist_screen.dart';
import 'music_collection_screen.dart';
import 'music_focus.dart';
import 'music_ui.dart';

/// Search, with the kind chips VyseTV puts over its results: everything first,
/// then one kind at a time.
///
/// The engine answers two ways — its own catalogue (`searchFull`, which knows
/// albums, artists and playlists) and YouTube Music (`searchOnly`, which knows
/// everything else). Both are asked; the chips switch which half is shown.
class MusicSearchScreen extends StatefulWidget {
  const MusicSearchScreen({super.key, this.search, this.ytSearch});

  final Future<MusicSearchData> Function(String query)? search;
  final Future<List<YtItem>> Function(String query, YtKind kind)? ytSearch;

  static Route<void> route() =>
      MaterialPageRoute(builder: (_) => const MusicSearchScreen());

  @override
  State<MusicSearchScreen> createState() => _MusicSearchScreenState();
}

class _MusicSearchScreenState extends State<MusicSearchScreen> {
  final _query = TextEditingController();
  MusicSearchData? _data;
  bool _busy = false;
  bool _asked = false;
  YtKind? _kind;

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
    MusicSearchData data;
    try {
      data = await (widget.search ?? MusicService.instance.searchFull)(term);
    } catch (_) {
      data = MusicSearchData.empty;
    }
    if (!mounted) return;
    setState(() {
      _data = data;
      _busy = false;
    });
  }

  bool get _empty {
    final d = _data;
    if (d == null) return false;
    return d.tracks.isEmpty && d.albums.isEmpty && d.artists.isEmpty;
  }

  @override
  Widget build(BuildContext context) {
    final data = _data;
    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        backgroundColor: AppColors.bg,
        titleSpacing: 0,
        title: TextField(
          controller: _query,
          autofocus: true,
          textInputAction: TextInputAction.search,
          onSubmitted: (_) => _run(),
          style: AppText.body,
          decoration: InputDecoration(
            hintText: 'Songs, albums, artists',
            hintStyle: AppText.body.copyWith(color: Colors.white38),
            border: InputBorder.none,
          ),
        ),
        actions: [
          if (_busy)
            const Padding(
              padding: EdgeInsets.only(right: 16),
              child: Center(
                child: SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
            )
          else
            IconButton(
              icon: const Icon(Icons.search_rounded),
              onPressed: _run,
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 96),
        children: [
          if (data != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 6, 12, 6),
              child: _Chips(
                value: _kind,
                onChanged: (k) => setState(() => _kind = k),
              ),
            ),
          if (_busy && data == null)
            const Padding(
              padding: EdgeInsets.all(32),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_asked && _empty && !_busy)
            Padding(
              padding: const EdgeInsets.all(32),
              child: Column(
                children: [
                  const Icon(Icons.search_off_rounded,
                      size: 40, color: Colors.white38),
                  const SizedBox(height: 12),
                  Text(context.l10n.noSongsFound, style: AppText.body),
                ],
              ),
            )
          else if (data != null)
            ..._sections(context, data),
        ],
      ),
    );
  }

  List<Widget> _sections(BuildContext context, MusicSearchData data) {
    final out = <Widget>[];
    final kind = _kind;

    if (kind == null && data.tracks.isNotEmpty) {
      out.add(_Heading('Songs'));
      for (var i = 0; i < data.tracks.length; i++) {
        out.add(
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: SongRow(
              track: data.tracks[i],
              onTap: () => playTracks(context, data.tracks, start: i),
            ),
          ),
        );
      }
    }

    if ((kind == null || kind == YtKind.album) && data.albums.isNotEmpty) {
      out.add(_Heading('Albums'));
      out.add(
        _Strip(
          children: [
            for (final a in data.albums)
              YtCard(
                title: a.title,
                subtitle: a.artistName,
                coverUrl: a.coverUrl,
                onTap: () =>
                    Navigator.of(context).push(MusicCollectionScreen.album(a)),
              ),
          ],
        ),
      );
    }

    if ((kind == null || kind == YtKind.artist) && data.artists.isNotEmpty) {
      out.add(_Heading('Artists'));
      out.add(
        _Strip(
          children: [
            for (final a in data.artists)
              YtCard(
                title: a.name,
                subtitle: a.albumCount > 0 ? '${a.albumCount} albums' : '',
                coverUrl: a.pictureUrl,
                round: true,
                width: 120,
                onTap: () => Navigator.of(
                  context,
                ).push(MusicArtistScreen.route(a)),
              ),
          ],
        ),
      );
    }

    if (kind == null && data.playlists.isNotEmpty) {
      out.add(_Heading('Playlists'));
      out.add(
        _Strip(
          children: [
            for (final p in data.playlists)
              YtCard(
                title: p.title,
                subtitle: p.trackCount > 0 ? songCount(p.trackCount) : '',
                coverUrl: p.coverUrl,
                onTap: () => Navigator.of(context).push(
                  MusicCollectionScreen.fromYt(
                    YtItem(
                      kind: YtKind.playlist,
                      id: p.id,
                      title: p.title,
                      thumb: p.coverUrl,
                    ),
                  ),
                ),
              ),
          ],
        ),
      );
    }
    return out;
  }
}

class _Chips extends StatelessWidget {
  const _Chips({required this.value, required this.onChanged});

  final YtKind? value;
  final ValueChanged<YtKind?> onChanged;

  static const _options = <(YtKind?, String)>[
    (null, 'All'),
    (YtKind.song, 'Songs'),
    (YtKind.album, 'Albums'),
    (YtKind.artist, 'Artists'),
    (YtKind.playlist, 'Playlists'),
  ];

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 38,
    child: ListView.separated(
      scrollDirection: Axis.horizontal,
      itemCount: _options.length,
      separatorBuilder: (_, _) => const SizedBox(width: 8),
      itemBuilder: (context, i) {
        final (kind, label) = _options[i];
        final on = kind == value;
        return MusicTap(
          onTap: () => onChanged(kind),
          radius: 12,
          label: label,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: on ? AppColors.accent : AppColors.surface,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              label,
              style: AppText.caption.copyWith(
                fontWeight: FontWeight.w700,
                color: on ? Colors.white : Colors.white70,
              ),
            ),
          ),
        );
      },
    ),
  );
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
    child: Text(text, style: AppText.headline),
  );
}

class _Strip extends StatelessWidget {
  const _Strip({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 224,
    child: ListView.separated(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      itemCount: children.length,
      separatorBuilder: (_, _) => const SizedBox(width: 12),
      itemBuilder: (_, i) => children[i],
    ),
  );
}
