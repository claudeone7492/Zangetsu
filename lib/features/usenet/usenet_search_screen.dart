import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/di/injector.dart';
import '../../core/models/video_source.dart';
import '../../core/playback/resume_store.dart';
import '../../core/theme/app_colors.dart';
import '../../core/ui/settings_widgets.dart';
import '../../core/theme/app_text.dart';
import '../../core/vendored/usenet/usenet_play.dart';
import '../../core/vendored/usenet/usenet_search.dart';
import '../../core/vendored/usenet/usenet_sources.dart';
import '../../core/vendored/usenet/usenet_streams.dart';
import '../../features/player/player_screen.dart';
import '../../l10n/l10n.dart';

/// Search → Usenet: your own indexers, searched from this device, and the
/// releases they find opened through the engine and played like any other
/// source.
///
/// Everything here is the ported upstream layer: [UsenetSearch] ranks and
/// filters, [UsenetPlay] opens the NZB over NNTP and answers with an HTTP
/// address on localhost the player reads as it would a remote file.
class UsenetSearchScreen extends StatefulWidget {
  const UsenetSearchScreen({super.key, this.initial});

  /// What to search for. The Sources sheet on a title passes this so the
  /// screen opens already asking, instead of making the viewer retype the
  /// name they just tapped.
  final AddonTarget? initial;

  static Route<void> route({AddonTarget? initial}) =>
      MaterialPageRoute(builder: (_) => UsenetSearchScreen(initial: initial));

  @override
  State<UsenetSearchScreen> createState() => _UsenetSearchScreenState();
}

class _UsenetSearchScreenState extends State<UsenetSearchScreen> {
  final _query = TextEditingController();
  final _year = TextEditingController();
  final _season = TextEditingController(text: '1');
  final _episode = TextEditingController(text: '1');

  bool _series = false;
  bool _searching = false;
  String? _opening;
  String? _problem;
  List<AddonStream> _results = const [];
  List<String> _failures = const [];
  bool _searched = false;

  @override
  void initState() {
    super.initState();
    final initial = widget.initial;
    if (initial == null) return;
    _query.text = initial.title ?? '';
    if (initial.year != null) _year.text = '${initial.year}';
    _series = initial.season != null && initial.episode != null;
    if (initial.season != null) _season.text = '${initial.season}';
    if (initial.episode != null) _episode.text = '${initial.episode}';
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _search();
    });
  }

  @override
  void dispose() {
    for (final c in [_query, _year, _season, _episode]) {
      c.dispose();
    }
    super.dispose();
  }

  int? get _seasonNumber => int.tryParse(_season.text.trim());

  int? get _episodeNumber => int.tryParse(_episode.text.trim());

  Future<void> _search() async {
    final title = _query.text.trim();
    if (title.isEmpty) return;
    if (_series && (_seasonNumber == null || (_episodeNumber ?? 0) < 1)) {
      setState(() => _problem = context.l10n.usenetSeason);
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _searching = true;
      _problem = null;
      _failures = const [];
      _results = const [];
      _searched = false;
    });
    final target = AddonTarget(
      type: _series ? 'series' : 'movie',
      title: title,
      year: int.tryParse(_year.text.trim()),
      season: _series ? _seasonNumber : null,
      episode: _series ? _episodeNumber : null,
    );
    final found = await UsenetSearch.instance.search(
      Addon.usenet,
      target,
      refresh: true,
      onSome: (soFar) {
        if (mounted) setState(() => _results = soFar);
      },
    );
    if (!mounted) return;
    setState(() {
      _searching = false;
      _searched = true;
      _results = found?.streams ?? const [];
      _failures = found?.failures ?? const [];
    });
  }

  /// Opens [pick] through the engine and hands the localhost address to the
  /// player. The wait is the engine starting and the NZB being parsed, so it is
  /// shown on the row itself rather than as a blocking dialog.
  Future<void> _play(AddonStream pick) async {
    setState(() {
      _opening = pick.url;
      _problem = null;
    });
    try {
      final session = await UsenetPlay.open(
        pick,
        season: _series ? _seasonNumber : null,
        episode: _series ? _episodeNumber : null,
      );
      if (!mounted) return;
      setState(() => _opening = null);
      UsenetPlay.played(pick);
      final source = VideoSource(
        url: session.url,
        label: pick.name.isEmpty ? session.filename : pick.name,
        container: SourceContainer.unknown,
      );
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => PlayerScreen(
            sourceId: 'usenet',
            resume: sl<ResumeStore>(),
            resolveSources: (_) async => [source],
            initialSource: source,
            showTitle: _query.text.trim(),
            peek: true,
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _opening = null;
        _problem = UsenetPlay.shortReason(e);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Scaffold(
      appBar: settingsAppBar(l10n.usenetSearchReleases),
      body: ValueListenableBuilder<UsenetSources>(
        valueListenable: UsenetSourcesStore.current,
        builder: (context, sources, _) {
          final ready = sources.usable;
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
            children: [
              if (!ready)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(
                    l10n.usenetNoSources,
                    style: AppText.caption.copyWith(color: AppColors.danger),
                  ),
                ),
              TextField(
                controller: _query,
                textInputAction: TextInputAction.search,
                onSubmitted: (_) => ready ? _search() : null,
                decoration: InputDecoration(
                  labelText: l10n.usenetSearchHint,
                  prefixIcon: const Icon(Icons.search_rounded),
                ),
              ),
              const SizedBox(height: 8),
              SegmentedButton<bool>(
                segments: [
                  ButtonSegment(value: false, label: Text(l10n.usenetMovie)),
                  ButtonSegment(value: true, label: Text(l10n.usenetSeries)),
                ],
                selected: {_series},
                onSelectionChanged: (s) => setState(() => _series = s.first),
              ),
              const SizedBox(height: 8),
              if (_series)
                Row(
                  children: [
                    Expanded(
                      child: _NumberField(
                        controller: _season,
                        label: l10n.usenetSeason,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _NumberField(
                        controller: _episode,
                        label: l10n.usenetEpisode,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _NumberField(
                        controller: _year,
                        label: l10n.usenetYear,
                      ),
                    ),
                  ],
                )
              else
                _NumberField(controller: _year, label: l10n.usenetYear),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: ready && !_searching ? _search : null,
                icon: _searching
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.search_rounded),
                label: Text(l10n.usenetSearchReleases),
              ),
              if (_problem case final p?)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(
                    p,
                    style: AppText.caption.copyWith(color: AppColors.danger),
                  ),
                ),
              for (final f in _failures)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(f, style: AppText.caption),
                ),
              if (_searched && !_searching && _results.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 24),
                  child: Text(
                    l10n.usenetNothingFound,
                    style: AppText.caption,
                    textAlign: TextAlign.center,
                  ),
                ),
              for (final s in _results)
                _ResultRow(
                  stream: s,
                  opening: _opening == s.url,
                  onTap: _opening == null ? () => _play(s) : null,
                ),
            ],
          );
        },
      ),
    );
  }
}

class _NumberField extends StatelessWidget {
  const _NumberField({required this.controller, required this.label});

  final TextEditingController controller;
  final String label;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      keyboardType: TextInputType.number,
      inputFormatters: [
        FilteringTextInputFormatter.digitsOnly,
        LengthLimitingTextInputFormatter(4),
      ],
      decoration: InputDecoration(labelText: label),
    );
  }
}

class _ResultRow extends StatelessWidget {
  const _ResultRow({
    required this.stream,
    required this.opening,
    required this.onTap,
  });

  final AddonStream stream;
  final bool opening;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final badges = UsenetSearch.badgesOf(stream);
    return Card(
      color: AppColors.settingsCard,
      margin: const EdgeInsets.only(top: 8),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      stream.name.isEmpty ? 'Usenet' : stream.name,
                      style: AppText.body,
                    ),
                  ),
                  if (opening)
                    const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  else
                    Icon(
                      Icons.play_circle_outline_rounded,
                      color: AppColors.accent,
                    ),
                ],
              ),
              if (stream.description.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(stream.description, style: AppText.caption),
                ),
              if (badges.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Wrap(
                    spacing: 6,
                    children: [
                      for (final b in badges)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.surface,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(b.text, style: AppText.caption),
                        ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
