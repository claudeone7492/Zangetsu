import 'package:flutter/material.dart';

import '../../core/music/music_player.dart';
import '../../core/music/music_service.dart';
import '../../core/music/music_track.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../l10n/l10n.dart';
import 'music_collection_screen.dart';
import 'music_focus.dart';
import 'music_now_playing_screen.dart';

/// One artist: who they are, what to play first, what else they made, and who
/// sounds like them.
///
/// The search payload already knows an artist's name and picture, so the screen
/// opens on those and fills in underneath — a slow or absent request never
/// leaves an empty page behind a spinner.
class MusicArtistScreen extends StatefulWidget {
  const MusicArtistScreen({
    super.key,
    required this.artistId,
    required this.name,
    this.coverUrl = '',
    this.resolveName,
    this.load,
    this.play,
    this.openPlayer = true,
  });

  final String artistId;
  final String name;
  final String coverUrl;

  /// Injected by tests; turns a name into the catalogue's artist. Only asked
  /// when [artistId] is empty.
  final Future<MusicArtist?> Function(String name)? resolveName;

  /// Injected by tests; the app asks the music service.
  final Future<MusicArtistDetails?> Function(String id)? load;

  /// Injected by tests; the app plays through the single music player.
  final Future<void> Function(List<MusicTrack> tracks, {bool shuffled})? play;

  /// Whether a tap here also opens the now-playing screen. The app does; a
  /// test that only cares which tracks were handed over turns it off.
  final bool openPlayer;

  static Route<void> route(
    MusicArtist artist, {
    Future<MusicArtistDetails?> Function(String id)? load,
    Future<void> Function(List<MusicTrack> tracks, {bool shuffled})? play,
    bool openPlayer = true,
  }) => MaterialPageRoute(
    builder: (_) => MusicArtistScreen(
      artistId: artist.id,
      name: artist.name,
      coverUrl: artist.pictureUrl,
      load: load,
      play: play,
      openPlayer: openPlayer,
    ),
  );

  /// An artist the caller only knows by name — a YouTube Music shelf row,
  /// whose id the catalogue has never seen. The page opens on the name and
  /// picture it was given and asks the catalogue who that is; if the catalogue
  /// has nobody by that name, the page says so instead of pretending.
  static Route<void> byName(
    String name, {
    String coverUrl = '',
    Future<MusicArtist?> Function(String name)? resolve,
    Future<MusicArtistDetails?> Function(String id)? load,
    Future<void> Function(List<MusicTrack> tracks, {bool shuffled})? play,
  }) => MaterialPageRoute(
    builder: (_) => MusicArtistScreen(
      artistId: '',
      name: name,
      coverUrl: coverUrl,
      resolveName: resolve,
      load: load,
      play: play,
    ),
  );

  @override
  State<MusicArtistScreen> createState() => _MusicArtistScreenState();
}

class _MusicArtistScreenState extends State<MusicArtistScreen> {
  Future<MusicArtistDetails?>? _details;
  bool _allTracks = false;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _ask();
  }

  void _ask() {
    _failed = false;
    _details = _detailsFor(widget.artistId);
  }

  Future<MusicArtistDetails?> _detailsFor(String id) async {
    final load = widget.load ?? MusicService.instance.fetchArtistDetails;
    if (id.isNotEmpty) return load(id);
    final resolve = widget.resolveName ?? MusicService.instance.artistByName;
    final artist = await resolve(widget.name);
    if (artist == null || artist.id.isEmpty) return null;
    return load(artist.id);
  }

  Future<void> _playTracks(
    List<MusicTrack> tracks, {
    bool shuffled = false,
  }) async {
    if (tracks.isEmpty) return;
    final play =
        widget.play ??
        (tracks, {shuffled = false}) =>
            MusicPlayer.instance.playQueue(tracks, shuffled: shuffled);
    await play(tracks, shuffled: shuffled);
    if (!mounted || !widget.openPlayer) return;
    await Navigator.of(context).push(MusicNowPlayingScreen.route());
  }

  void _openArtist(MusicArtist artist) {
    Navigator.of(context).push(
      MusicArtistScreen.route(artist, load: widget.load, play: widget.play),
    );
  }

  void _retry() => setState(_ask);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.defaultBg,
      appBar: AppBar(
        backgroundColor: AppColors.defaultBg,
        title: Text(widget.name, style: AppText.title),
      ),
      body: FutureBuilder<MusicArtistDetails?>(
        future: _details,
        builder: (context, snap) {
          final details = snap.data;
          final artist = details?.artist;
          final popular = details?.topTracks ?? const <MusicTrack>[];
          final loading = snap.connectionState != ConnectionState.done;
          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
            children: [
              _Header(
                name: artist?.name.isNotEmpty == true
                    ? artist!.name
                    : widget.name,
                cover: artist?.pictureUrl.isNotEmpty == true
                    ? artist!.pictureUrl
                    : widget.coverUrl,
                fans: artist?.fanCount ?? 0,
                onPlay: popular.isEmpty ? null : () => _playTracks(popular),
                onShuffle: popular.isEmpty
                    ? null
                    : () => _playTracks(popular, shuffled: true),
              ),
              const SizedBox(height: 18),
              if (_failed || (snap.hasError) || (!loading && details == null))
                _Failed(onRetry: _retry)
              else if (loading)
                const Padding(
                  padding: EdgeInsets.only(top: 40),
                  child: Center(child: CircularProgressIndicator()),
                )
              else
                ..._loaded(details!),
            ],
          );
        },
      ),
    );
  }

  List<Widget> _loaded(MusicArtistDetails details) {
    final popular = details.topTracks;
    return [
      if (popular.isNotEmpty) ...[
        _ShelfLabel('Popular'),
        for (final (i, track) in _shown(popular).indexed)
          _TrackRow(
            number: i + 1,
            track: track,
            onTap: () => _playTracks(popular, shuffled: false),
          ),
        if (popular.length > _popularLimit)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: () => setState(() => _allTracks = !_allTracks),
              child: Text(
                _allTracks ? 'Show less' : 'Show all ${popular.length}',
              ),
            ),
          ),
        const SizedBox(height: 14),
      ],
      if (details.albums.isNotEmpty) ...[
        _ShelfLabel(context.l10n.albums),
        _Row(
          height: 232,
          children: [
            for (final album in details.albums.take(20))
              _AlbumTile(
                album: album,
                fallbackArtist: details.artist.name,
                onTap: () => Navigator.of(
                  context,
                ).push(MusicCollectionScreen.album(album)),
              ),
          ],
        ),
        const SizedBox(height: 14),
      ],
      if (details.relatedArtists.isNotEmpty) ...[
        _ShelfLabel('Fans also like'),
        _Row(
          height: 196,
          children: [
            for (final related in details.relatedArtists)
              _RelatedTile(artist: related, onTap: () => _openArtist(related)),
          ],
        ),
      ],
    ];
  }

  static const _popularLimit = 5;

  List<MusicTrack> _shown(List<MusicTrack> tracks) =>
      _allTracks ? tracks : tracks.take(_popularLimit).toList();
}

class _Header extends StatelessWidget {
  const _Header({
    required this.name,
    required this.cover,
    required this.fans,
    required this.onPlay,
    required this.onShuffle,
  });

  final String name;
  final String cover;
  final int fans;
  final VoidCallback? onPlay;
  final VoidCallback? onShuffle;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        ClipOval(
          child: SizedBox(
            width: 108,
            height: 108,
            child: cover.isEmpty
                ? ColoredBox(
                    color: AppColors.surface2,
                    child: const Icon(Icons.person_rounded, size: 48),
                  )
                : Image.network(
                    cover,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => ColoredBox(
                      color: AppColors.surface2,
                      child: const Icon(Icons.person_rounded, size: 48),
                    ),
                  ),
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'ARTIST',
                style: AppText.caption.copyWith(
                  color: AppColors.accent,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.2,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppText.headline,
              ),
              if (fans > 0) ...[
                const SizedBox(height: 4),
                Text(_fans(fans), style: AppText.caption),
              ],
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilledButton.icon(
                    onPressed: onPlay,
                    icon: const Icon(Icons.play_arrow_rounded),
                    label: Text(context.l10n.play),
                  ),
                  OutlinedButton.icon(
                    onPressed: onShuffle,
                    icon: const Icon(Icons.shuffle_rounded),
                    label: const Text('Shuffle'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  static String _fans(int count) {
    if (count >= 1000000) {
      final millions = count / 1000000;
      return '${millions.toStringAsFixed(millions < 10 ? 1 : 0)}M fans';
    }
    if (count >= 1000) return '${(count / 1000).round()}K fans';
    return '$count fans';
  }
}

class _ShelfLabel extends StatelessWidget {
  const _ShelfLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text(text, style: AppText.title),
  );
}

class _Row extends StatelessWidget {
  const _Row({required this.height, required this.children});

  final double height;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: height,
    child: ListView.separated(
      scrollDirection: Axis.horizontal,
      itemCount: children.length,
      separatorBuilder: (_, _) => const SizedBox(width: 12),
      itemBuilder: (_, i) => children[i],
    ),
  );
}

class _TrackRow extends StatelessWidget {
  const _TrackRow({
    required this.number,
    required this.track,
    required this.onTap,
  });

  final int number;
  final MusicTrack track;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => MusicTap(
    onTap: onTap,
    label: track.title,
    child: ListTile(
      contentPadding: EdgeInsets.zero,
      leading: SizedBox(
        width: 24,
        child: Text('$number', style: AppText.caption),
      ),
      title: Text(track.title, style: AppText.body),
      subtitle: track.album.isEmpty
          ? null
          : Text(track.album, style: AppText.caption),
      trailing: Text(track.formattedDuration, style: AppText.caption),
      onTap: onTap,
    ),
  );
}

class _AlbumTile extends StatelessWidget {
  const _AlbumTile({
    required this.album,
    required this.fallbackArtist,
    required this.onTap,
  });

  final MusicAlbum album;
  final String fallbackArtist;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final artist =
        album.artistName.isEmpty || album.artistName == 'Unknown Artist'
        ? fallbackArtist
        : album.artistName;
    final year = album.releaseDate.length >= 4
        ? album.releaseDate.substring(0, 4)
        : '';
    return SizedBox(
      width: 148,
      child: MusicTap(
        onTap: onTap,
        label: album.title,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: SizedBox(
                width: 148,
                height: 148,
                child: album.coverUrl.isEmpty
                    ? ColoredBox(
                        color: AppColors.surface2,
                        child: const Icon(Icons.album_rounded, size: 40),
                      )
                    : Image.network(
                        album.coverUrl,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => ColoredBox(
                          color: AppColors.surface2,
                          child: const Icon(Icons.album_rounded, size: 40),
                        ),
                      ),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              album.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppText.body,
            ),
            Text(
              [artist, if (year.isNotEmpty) year].join(' · '),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppText.caption,
            ),
          ],
        ),
      ),
    );
  }
}

class _RelatedTile extends StatelessWidget {
  const _RelatedTile({required this.artist, required this.onTap});

  final MusicArtist artist;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 124,
    child: MusicTap(
      onTap: onTap,
      label: artist.name,
      child: Column(
        children: [
          ClipOval(
            child: SizedBox(
              width: 108,
              height: 108,
              child: artist.pictureUrl.isEmpty
                  ? ColoredBox(
                      color: AppColors.surface2,
                      child: const Icon(Icons.person_rounded, size: 36),
                    )
                  : Image.network(
                      artist.pictureUrl,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => ColoredBox(
                        color: AppColors.surface2,
                        child: const Icon(Icons.person_rounded, size: 36),
                      ),
                    ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            artist.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppText.body,
          ),
        ],
      ),
    ),
  );
}

class _Failed extends StatelessWidget {
  const _Failed({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 40),
    child: Column(
      children: [
        const Icon(Icons.wifi_off_rounded, size: 40),
        const SizedBox(height: 10),
        Text("Couldn't load this artist", style: AppText.body),
        const SizedBox(height: 4),
        Text(
          'Check your connection and try again.',
          style: AppText.caption,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 12),
        OutlinedButton(onPressed: onRetry, child: Text(context.l10n.retry)),
      ],
    ),
  );
}
