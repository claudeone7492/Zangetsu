import 'package:flutter/material.dart';

import '../../core/scrapers_port/anime/anime_registry.dart';
import '../../core/scrapers_port/anime/anime_sources.dart';
import '../../core/scrapers_port/febbox_account.dart';
import '../../core/scrapers_port/febbox.dart' show FebBoxUser;
import '../../core/scrapers_port/port_film_source.dart';
import '../../core/scrapers_port/ported_source_settings.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../core/ui/settings_widgets.dart';

/// The sources vendored from VyseTV: one switch each, plus the master switch
/// that decides whether the set is asked at all when a film or episode opens.
class PortedSourcesScreen extends StatefulWidget {
  const PortedSourcesScreen({super.key});

  @override
  State<PortedSourcesScreen> createState() => _PortedSourcesScreenState();
}

class _PortedSourcesScreenState extends State<PortedSourcesScreen> {
  final _settings = PortedSourceSettings.instance;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _settings.load();
    _settings.addListener(_onChanged);
  }

  @override
  void dispose() {
    _settings.removeListener(_onChanged);
    super.dispose();
  }

  void _onChanged() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final q = _query.trim().toLowerCase();
    final anime = [
      for (final s in workingAnimeServers)
        if (q.isEmpty ||
            s.name.toLowerCase().contains(q) ||
            s.note.toLowerCase().contains(q))
          s,
    ];
    final sources = [
      for (final s in portedFilmSources)
        if (q.isEmpty ||
            s.name.toLowerCase().contains(q) ||
            s.id.toLowerCase().contains(q) ||
            s.note.toLowerCase().contains(q))
          s,
    ];
    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: settingsAppBar('VyseTV sources'),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          SwitchListTile(
            value: _settings.isOn,
            onChanged: (v) => _settings.setOn(v),
            title: Text(
              'Ask these sources when a film or episode opens',
              style: AppText.body.copyWith(color: AppColors.textPrimary),
            ),
            subtitle: Text(
              '${_settings.enabledCount} of ${portedFilmSources.length} on · '
              'asked alongside your own source, never instead of it',
              style: AppText.caption.copyWith(color: AppColors.textSecondary),
            ),
          ),
          Row(
            children: [
              TextButton(
                onPressed: () => _settings.setAll(true),
                child: const Text('Enable all'),
              ),
              TextButton(
                onPressed: () => _settings.setAll(false),
                child: const Text('Disable all'),
              ),
            ],
          ),
          const Divider(color: AppColors.hairline, height: 1),
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 12, 4, 4),
            child: TextField(
              onChanged: (v) => setState(() => _query = v),
              style: AppText.body.copyWith(color: AppColors.textPrimary),
              decoration: const InputDecoration(
                isDense: true,
                prefixIcon: Icon(Icons.search_rounded),
                hintText: 'Search sources',
              ),
            ),
          ),
          for (final s in sources) _tile(s),
          if (q.isEmpty) ...[
            const Divider(color: AppColors.hairline, height: 24),
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 0, 4, 4),
              child: Text(
                'Anime servers · ${_settings.animeEnabledCount} of '
                '${workingAnimeServers.length} on',
                style: AppText.body.copyWith(color: AppColors.textPrimary),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
              child: Text(
                'Asked by AniList identity when an episode opens.',
                style: AppText.caption.copyWith(color: AppColors.textSecondary),
              ),
            ),
            for (final s in anime) _animeTile(s),
          ],
          if (sources.isEmpty && q.isNotEmpty)
            Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                'No source matches "$_query".',
                style: AppText.body.copyWith(color: AppColors.textSecondary),
              ),
            ),
        ],
      ),
    );
  }

  Widget _animeTile(AnimeServer s) => SwitchListTile(
    value: _settings.isAnimeEnabled(s.name),
    onChanged: (v) => _settings.setAnimeEnabled(s.name, v),
    title: Text(
      s.name,
      style: AppText.body.copyWith(color: AppColors.textPrimary),
    ),
    subtitle: Text(
      [s.note, if (s.adult) 'adult only'].join(' · '),
      style: AppText.caption.copyWith(color: AppColors.textSecondary),
    ),
  );

  Widget _tile(FilmSource s) {
    if (s.id == 'febbox') {
      return Column(children: [_switchTile(s), _febBoxAccount()]);
    }
    return _switchTile(s);
  }

  /// FebBox is the half of MovieBox that needs an account: showbox finds the
  /// title, the account's cookie turns the share into files.
  Widget _febBoxAccount() => ValueListenableBuilder<bool>(
    valueListenable: FebBox.signedIn,
    builder: (context, signedIn, _) => ValueListenableBuilder<FebBoxUser?>(
      valueListenable: FebBox.user,
      builder: (context, user, _) => ListTile(
        dense: true,
        title: Text(
          signedIn
              ? 'Signed in${user == null ? '' : ' · ${user.describe}'}'
              : 'Not signed in',
          style: AppText.caption.copyWith(color: AppColors.textSecondary),
        ),
        trailing: TextButton(
          onPressed: () => _askFebBoxToken(signedIn),
          child: Text(signedIn ? 'Sign out' : 'Add token'),
        ),
      ),
    ),
  );

  Future<void> _askFebBoxToken(bool signedIn) async {
    if (signedIn) {
      await FebBox.signOut();
      return;
    }
    final controller = TextEditingController();
    final token = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('FebBox token'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'ui cookie from febbox.com',
            hintText: 'Paste the value, not "ui="',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, controller.text),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (token == null || token.trim().isEmpty || !mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      final who = await FebBox.signIn(token);
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            who == null
                ? "FebBox didn't accept that token."
                : 'Signed in to FebBox (${who.describe}).',
          ),
        ),
      );
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(content: Text("Couldn't reach FebBox. Try again.")),
      );
    }
  }

  Widget _switchTile(FilmSource s) {
    final tags = [
      if (s.filmsOnly) 'films only',
      if (s.showsOnly) 'episodes only',
      if (!s.isReady) 'needs sign-in',
    ];
    return SwitchListTile(
      value: _settings.isEnabled(s.id),
      onChanged: (v) => _settings.setEnabled(s.id, v),
      title: Text(
        s.name,
        style: AppText.body.copyWith(color: AppColors.textPrimary),
      ),
      subtitle: Text(
        [s.note, ...tags].join(' · '),
        style: AppText.caption.copyWith(color: AppColors.textSecondary),
      ),
    );
  }
}
