import 'package:flutter/material.dart';

import '../../core/di/injector.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../core/ui/settings_widgets.dart';
import '../../core/universal/universal_config.dart';
import '../../core/universal/universal_manager.dart';
import '../../core/universal/universal_presets.dart';

/// Settings › Providers › Sites: manga sites added from a theme preset, so a
/// new source costs an address rather than a hand-written config.
///
/// The config a preset writes is an ordinary universal config — it is stored,
/// backed up, searched and read by the same engine as every other one; this
/// screen only saves the reader from writing the JSON for a family it already
/// knows.
class SiteSourcesScreen extends StatefulWidget {
  const SiteSourcesScreen({super.key});

  @override
  State<SiteSourcesScreen> createState() => _SiteSourcesScreenState();
}

class _SiteSourcesScreenState extends State<SiteSourcesScreen> {
  UniversalManager get _manager => sl<UniversalManager>();

  List<UniversalConfig> get _sites => [
    for (final c in _manager.all)
      if (c.type == 'manga' || c.type == 'novel') c,
  ];

  Future<void> _add() async {
    final made = await showDialog<UniversalConfig>(
      context: context,
      builder: (_) => const AddSiteDialog(),
    );
    if (made == null || !mounted) return;
    await _manager.installAll([made]);
    if (mounted) setState(() {});
  }

  Future<void> _remove(UniversalConfig c) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: Text('Remove ${c.name}?', style: AppText.title),
        content: Text(
          'Its chapters stay in your library, but nothing new will be found '
          'until it is added again.',
          style: AppText.body.copyWith(color: AppColors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Keep'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await _manager.uninstall(c.id);
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final sites = _sites;
    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: settingsAppBar('Sites'),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _add,
        backgroundColor: AppColors.accent,
        foregroundColor: AppColors.bg,
        icon: const Icon(Icons.add_rounded),
        label: const Text('Add a site'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
        children: [
          Text(
            'Manga sites, added from the theme they run on',
            style: AppText.body.copyWith(color: AppColors.textPrimary),
          ),
          const SizedBox(height: 4),
          Text(
            'A preset knows one site family — Madara, MangaThemesia, a '
            'one-series blog — and writes the config for the address you give '
            'it. Everything after that is the same reader as any other source.',
            style: AppText.caption.copyWith(color: AppColors.textSecondary),
          ),
          const Divider(color: AppColors.hairline, height: 28),
          if (sites.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Text(
                'No sites yet. Add one from its address.',
                style: AppText.body.copyWith(color: AppColors.textSecondary),
              ),
            ),
          for (final c in sites)
            _SiteRow(config: c, onRemove: () => _remove(c)),
        ],
      ),
    );
  }
}

class _SiteRow extends StatelessWidget {
  const _SiteRow({required this.config, required this.onRemove});

  final UniversalConfig config;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final preset = presetById(presetIdOf(config.raw));
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.hairline),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    config.name,
                    style: AppText.body.copyWith(color: AppColors.textPrimary),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    [
                      preset?.name ?? 'Universal config',
                      config.baseUrl,
                      if (config.lang.isNotEmpty) config.lang.toUpperCase(),
                    ].join(' · '),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.caption.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              onPressed: onRemove,
              tooltip: 'Remove',
              icon: const Icon(
                Icons.delete_outline_rounded,
                color: AppColors.textTertiary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Which family, what to call it, and where it is. The address is the only
/// thing that has to be typed: the name falls back to its host.
class AddSiteDialog extends StatefulWidget {
  const AddSiteDialog({super.key});

  @override
  State<AddSiteDialog> createState() => AddSiteDialogState();
}

class AddSiteDialogState extends State<AddSiteDialog> {
  UniversalPreset _preset = universalPresets.first;
  final _name = TextEditingController();
  final _address = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _address.dispose();
    super.dispose();
  }

  String get _normalised {
    var a = _address.text.trim();
    if (a.isEmpty) return '';
    if (!a.startsWith('http://') && !a.startsWith('https://')) {
      a = 'https://$a';
    }
    return a.endsWith('/') ? a : '$a/';
  }

  void _submit() {
    final address = _normalised;
    final uri = Uri.tryParse(address);
    if (uri == null || uri.host.isEmpty) {
      setState(() => _error = 'That address is not a site.');
      return;
    }
    final name = _name.text.trim().isEmpty
        ? siteIdOf(address)
        : _name.text.trim();
    try {
      final config = _preset.configFor(name: name, baseUrl: address);
      Navigator.pop(context, config);
    } on FormatException catch (e) {
      setState(() => _error = e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.surface,
      title: Text('Add a site', style: AppText.title),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'The theme it runs on',
              style: AppText.caption.copyWith(color: AppColors.textSecondary),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final p in universalPresets)
                  ChoiceChip(
                    label: Text(p.name),
                    selected: p.id == _preset.id,
                    onSelected: (_) => setState(() => _preset = p),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              _preset.note,
              style: AppText.caption.copyWith(color: AppColors.textSecondary),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _address,
              autofocus: true,
              keyboardType: TextInputType.url,
              style: AppText.body.copyWith(color: AppColors.textPrimary),
              decoration: const InputDecoration(
                labelText: 'Address',
                hintText: 'mangasite.com',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _name,
              style: AppText.body.copyWith(color: AppColors.textPrimary),
              decoration: const InputDecoration(
                labelText: 'Name (optional)',
                hintText: 'What it is called in the source list',
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(
                _error!,
                style: AppText.caption.copyWith(color: AppColors.danger),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        TextButton(onPressed: _submit, child: const Text('Add')),
      ],
    );
  }
}
