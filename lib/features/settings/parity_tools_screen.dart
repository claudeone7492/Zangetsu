import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/collections/nuvio_import.dart';
import '../../core/mihon/tachiyomi_backup.dart';
import '../../core/parity/parity_native.dart';
import '../../core/tracker/kitsu_service.dart';
import '../../core/tracker/shikimori_service.dart';
import '../../core/ui/help_sheet.dart';
import '../../core/ui/ui_scale.dart';
import '../../core/net/dns_providers.dart';
import '../../core/ui/detail_look.dart';
import '../../core/ui/header_prefs.dart';
import 'dns_mode_screen.dart';
import '../../l10n/l10n.dart';
import '../home/tmdb_browse_screen.dart';

/// One place for the integrations that used to have no entry point:
/// the two importers, the lossless endpoint, tracker configuration and the
/// in-app UI scale.
class ParityToolsScreen extends StatefulWidget {
  const ParityToolsScreen({super.key});

  @override
  State<ParityToolsScreen> createState() => _ParityToolsScreenState();
}

class _ParityToolsScreenState extends State<ParityToolsScreen> {
  final _nuvio = TextEditingController();
  final _tachiyomi = TextEditingController();
  String? _status;
  double _scale = UiScale.factor;
  int _header = HeaderPrefs.percent;
  List<String>? _voicePacks;
  bool _tdlib = false;

  @override
  void initState() {
    super.initState();
    unawaited(_loadVoicePacks());
  }

  Future<void> _loadVoicePacks() async {
    final packs = await ParityNative.voicePacks();
    final tdlib = await ParityNative.tdlibAvailable();
    if (mounted) {
      setState(() {
        _voicePacks = packs;
        _tdlib = tdlib;
      });
    }
  }

  @override
  void dispose() {
    _nuvio.dispose();
    _tachiyomi.dispose();
    super.dispose();
  }

  void _importNuvio() {
    try {
      final collections = NuvioImport.parse(_nuvio.text);
      final count = collections.fold<int>(0, (sum, c) => sum + c.items.length);
      setState(() => _status = 'Nuvio: ${collections.length} collections, $count titles');
    } catch (error) {
      setState(() => _status = 'Nuvio import failed: $error');
    }
  }

  void _importTachiyomi() {
    try {
      final entries = TachiyomiBackup.parse(_tachiyomi.text);
      setState(() => _status = 'Tachiyomi: ${entries.length} manga');
    } catch (error) {
      setState(() => _status = 'Tachiyomi import failed: $error');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Parity tools')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('Nuvio import', style: Theme.of(context).textTheme.titleMedium),
          TextField(
            controller: _nuvio,
            minLines: 3,
            maxLines: 6,
            decoration: InputDecoration(hintText: context.l10n.parityPasteNuvioExport),
          ),
          const SizedBox(height: 8),
          FilledButton(onPressed: _importNuvio, child: const Text('Parse Nuvio')),
          const Divider(height: 32),
          Text('Tachiyomi / Mihon import', style: Theme.of(context).textTheme.titleMedium),
          TextField(
            controller: _tachiyomi,
            minLines: 3,
            maxLines: 6,
            decoration: InputDecoration(hintText: context.l10n.parityPasteBackupJson),
          ),
          const SizedBox(height: 8),
          FilledButton(onPressed: _importTachiyomi, child: const Text('Parse backup')),
          const Divider(height: 32),
          const Divider(height: 32),
          Text('Trackers', style: Theme.of(context).textTheme.titleMedium),
          ListTile(
            title: const Text('Kitsu'),
            subtitle: Text(KitsuService.clientId.isEmpty ? 'Not configured' : 'Configured'),
          ),
          ListTile(
            title: const Text('Shikimori'),
            subtitle: Text(ShikimoriService.clientId.isEmpty ? 'Not configured' : 'Configured'),
          ),
          const Divider(height: 32),
          Text('UI scale', style: Theme.of(context).textTheme.titleMedium),
          Slider(
            value: _scale,
            min: UiScale.min,
            max: UiScale.max,
            divisions: 12,
            label: '${(_scale * 100).round()}%',
            onChanged: (value) {
              UiScale.set(value);
              setState(() => _scale = value);
            },
          ),
          Text(
            context.l10n.detailHeaderHeight,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          Slider(
            value: _header.toDouble(),
            min: HeaderPrefs.minPercent.toDouble(),
            max: HeaderPrefs.maxPercent.toDouble(),
            divisions: 10,
            label: '$_header%',
            onChanged: (value) {
              HeaderPrefs.setPercent(value.round());
              setState(() => _header = value.round());
            },
          ),
          ListTile(
            leading: const Icon(Icons.photo_size_select_actual_outlined),
            title: const Text('Title page'),
            subtitle: Text(
              DetailLook.classic
                  ? 'Old: the artwork runs behind the whole first screen'
                  : 'New: the artwork sits in a banner above the words',
            ),
            trailing: SegmentedButton<DetailPage>(
              segments: [
                for (final page in DetailPage.values)
                  ButtonSegment(value: page, label: Text(page.label)),
              ],
              selected: {DetailLook.page},
              showSelectedIcon: false,
              onSelectionChanged: (picked) async {
                await DetailLook.set(picked.first);
                setState(() {});
              },
            ),
          ),
          ListTile(
            leading: const Icon(Icons.movie_filter_outlined),
            title: Text(context.l10n.tmdbBrowse),
            subtitle: Text(context.l10n.tmdbTrending),
            onTap: () => Navigator.push(context, TmdbBrowseScreen.route()),
          ),
          ListTile(
            leading: const Icon(Icons.dns_outlined),
            title: Text(context.l10n.dnsMode),
            subtitle: Text(DnsProviders.byKey(DnsProviders.choice).label),
            onTap: () => Navigator.push(context, DnsModeScreen.route()),
          ),
          const Divider(height: 32),
          Text('Native seams', style: Theme.of(context).textTheme.titleMedium),
          ListTile(
            dense: true,
            title: const Text('Frame capture with subtitles'),
            subtitle: Text(
              ParityNative.isSupported
                  ? 'Saves to Pictures/Zangetsu'
                  : 'Android only; the raw-frame fallback is used',
            ),
          ),
          ListTile(
            dense: true,
            title: const Text('Background job keeper'),
            subtitle: Text(
              ParityNative.workLabel.isEmpty
                  ? 'Idle'
                  : 'Running: ${ParityNative.workLabel}',
            ),
          ),
          ListTile(
            dense: true,
            title: const Text('Offline voice packs'),
            subtitle: Text(
              _voicePacks == null
                  ? 'Checking…'
                  : _voicePacks!.isEmpty
                  ? 'None downloaded — hosted voices are used'
                  : '${_voicePacks!.length} installed: ${_voicePacks!.join(', ')}',
            ),
            trailing: ParityNative.isSupported
                ? TextButton(
                    onPressed: () {
                      unawaited(ParityNative.openTtsSettings());
                      // The packs are downloaded in another screen, so the
                      // list is stale on return; re-reading is the only way to
                      // see a fresh one.
                      unawaited(_loadVoicePacks());
                    },
                    child: const Text('Download'),
                  )
                : null,
          ),
          ListTile(
            dense: true,
            title: const Text('Telegram (TDLib)'),
            subtitle: Text(
              _tdlib
                  ? 'Linked — private channels available'
                  : 'Not in this build — Telegram streams public channels '
                        'through the web preview',
            ),
          ),
          const Divider(height: 32),
          ListTile(
            leading: const Icon(Icons.help_outline),
            title: const Text('How this page works'),
            onTap: () => showHelpSheet(
              context,
              title: 'Parity tools',
              body: 'Import your Nuvio collections and Tachiyomi library, point '
                  'the lossless source at your own server, and scale the UI.',
            ),
          ),
          if (_status != null) ...[
            const SizedBox(height: 16),
            Text(_status!, style: Theme.of(context).textTheme.bodyMedium),
          ],
        ],
      ),
    );
  }
}
