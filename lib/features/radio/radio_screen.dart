import 'package:flutter/material.dart';

import '../../core/di/injector.dart';
import '../../core/models/episode.dart';
import '../../core/models/video_source.dart';
import '../../core/playback/resume_store.dart';
import '../../core/radio/radio_library.dart';
import '../../core/radio/radio_service.dart';
import '../../core/radio/radio_station.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../l10n/l10n.dart';
import '../player/player_screen.dart';

/// Live internet radio: SomaFM's curated channels plus the Radio Browser
/// directory, with favourites, recents and the user's own stream URLs.
class RadioScreen extends StatefulWidget {
  const RadioScreen({super.key});

  @override
  State<RadioScreen> createState() => _RadioScreenState();
}

class _RadioScreenState extends State<RadioScreen> {
  final _service = RadioService();
  final _search = TextEditingController();

  RadioCategory _category = RadioCategory.featured;
  List<RadioStation> _stations = const [];
  bool _loading = true;
  String? _error;
  String _query = '';

  @override
  void initState() {
    super.initState();
    RadioLibrary.reload().then((_) {
      if (mounted) setState(() {});
    });
    _load(_category);
    RadioLibrary.favorites.addListener(_onLibraryChanged);
    RadioLibrary.custom.addListener(_onLibraryChanged);
  }

  @override
  void dispose() {
    RadioLibrary.favorites.removeListener(_onLibraryChanged);
    RadioLibrary.custom.removeListener(_onLibraryChanged);
    _search.dispose();
    super.dispose();
  }

  void _onLibraryChanged() {
    if (!mounted) return;
    if (_category == RadioCategory.favorites ||
        _category == RadioCategory.custom) {
      _load(_category);
    } else {
      setState(() {});
    }
  }

  Future<void> _load(RadioCategory category, {bool force = false}) async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final List<RadioStation> items;
      switch (category) {
        case RadioCategory.favorites:
          items = RadioLibrary.favorites.value;
        case RadioCategory.recents:
          items = RadioLibrary.recents.value;
        case RadioCategory.custom:
          items = RadioLibrary.custom.value;
        default:
          items = await _service.browse(category, forceRefresh: force);
      }
      if (!mounted) return;
      setState(() {
        _stations = items;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = '$e';
        _stations = const [];
        _loading = false;
      });
    }
  }

  Future<void> _runSearch(String value) async {
    final q = value.trim();
    setState(() => _query = q);
    if (q.isEmpty) return _load(_category);
    setState(() => _loading = true);
    try {
      final items = await _service.search(q);
      if (!mounted) return;
      setState(() {
        _stations = items;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = '$e';
        _loading = false;
      });
    }
  }

  Future<void> _play(RadioStation station) async {
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    String url;
    try {
      url = await _service.resolvePlayableUrl(station);
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text('Cannot tune into ${station.name}')),
      );
      return;
    }
    await RadioLibrary.recordRecent(station);
    _service.registerClick(station);
    if (!mounted) return;
    await navigator.push(
      MaterialPageRoute<void>(
        builder: (_) => PlayerScreen(
          sourceId: 'radio',
          episodes: [
            Episode(
              id: station.id,
              title: station.name,
              url: station.streamUrl,
              thumbnail: station.logoUrl,
            ),
          ],
          startIndex: 0,
          resume: sl<ResumeStore>(),
          resolveSources: (_) async => [
            VideoSource(
              url: url,
              quality: station.bitrate > 0 ? '${station.bitrate}k' : 'live',
              label: station.name,
              headers: const {},
              container: url.contains('.m3u8')
                  ? SourceContainer.hls
                  : SourceContainer.unknown,
            ),
          ],
          showTitle: station.name,
          cover: station.logoUrl,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        backgroundColor: AppColors.bg,
        elevation: 0,
        title: Text(
          'Radio',
          style: AppText.title.copyWith(color: AppColors.textPrimary),
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: () => _load(_category, force: true),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: TextField(
              controller: _search,
              onSubmitted: _runSearch,
              textInputAction: TextInputAction.search,
              style: AppText.body.copyWith(color: AppColors.textPrimary),
              decoration: InputDecoration(
                isDense: true,
                prefixIcon: const Icon(Icons.search_rounded),
                hintText: context.l10n.searchStations,
                hintStyle: AppText.body.copyWith(color: AppColors.textTertiary),
                suffixIcon: _query.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.close_rounded),
                        onPressed: () {
                          _search.clear();
                          _runSearch('');
                        },
                      ),
              ),
            ),
          ),
          SizedBox(
            height: 40,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              children: [
                for (final c in RadioCategory.values)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: ChoiceChip(
                      label: Text(c.label),
                      selected: _category == c && _query.isEmpty,
                      onSelected: (_) {
                        _search.clear();
                        setState(() {
                          _category = c;
                          _query = '';
                        });
                        _load(c);
                      },
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 4),
          Expanded(child: _body()),
        ],
      ),
    );
  }

  Widget _body() {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'Radio is unreachable right now.\n$_error',
            textAlign: TextAlign.center,
            style: AppText.body.copyWith(color: AppColors.textSecondary),
          ),
        ),
      );
    }
    if (_stations.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            _category == RadioCategory.favorites
                ? 'No favourites yet — tap a star on any station.'
                : _category == RadioCategory.custom
                ? 'No streams of your own yet.'
                : _category == RadioCategory.recents
                ? 'Nothing played yet.'
                : 'Nothing here right now.',
            textAlign: TextAlign.center,
            style: AppText.body.copyWith(color: AppColors.textSecondary),
          ),
        ),
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(8, 0, 8, 24),
      itemCount: _stations.length,
      separatorBuilder: (_, _) =>
          const Divider(color: AppColors.hairline, height: 1),
      itemBuilder: (context, i) => _tile(_stations[i]),
    );
  }

  Widget _tile(RadioStation s) {
    final fav = RadioLibrary.isFavorite(s.id);
    return ListTile(
      onTap: () => _play(s),
      leading: SizedBox(
        width: 44,
        height: 44,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: s.logoUrl == null
              ? Container(
                  color: AppColors.surface,
                  child: const Icon(
                    Icons.radio_rounded,
                    color: AppColors.textTertiary,
                  ),
                )
              : Image.network(
                  s.logoUrl!,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => Container(
                    color: AppColors.surface,
                    child: const Icon(
                      Icons.radio_rounded,
                      color: AppColors.textTertiary,
                    ),
                  ),
                ),
        ),
      ),
      title: Text(
        s.name,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: AppText.body.copyWith(color: AppColors.textPrimary),
      ),
      subtitle: Text(
        s.subtitle,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: AppText.caption.copyWith(color: AppColors.textSecondary),
      ),
      trailing: IconButton(
        tooltip: fav ? 'Remove favourite' : 'Favourite',
        icon: Icon(
          fav ? Icons.star_rounded : Icons.star_border_rounded,
          color: fav ? AppColors.defaultAccent : AppColors.textTertiary,
        ),
        onPressed: () => RadioLibrary.toggleFavorite(s),
      ),
    );
  }
}
