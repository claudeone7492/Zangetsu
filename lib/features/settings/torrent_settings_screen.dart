import 'package:dio/dio.dart';
import 'package:flutter/material.dart';

import '../../core/di/injector.dart';
import '../../core/torrent/torrserver.dart';
import '../../core/torrent/torrent_prefs.dart';
import '../../core/torrent/torrent_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../l10n/l10n.dart';
import '../../core/ui/settings_widgets.dart';

/// Per-torrent behavior: the mobile-data gate that defaults off (Wi-Fi only),
/// and the engine tuning ported from VyseTV's TorrServer settings.
class TorrentSettingsScreen extends StatefulWidget {
  const TorrentSettingsScreen({super.key});

  @override
  State<TorrentSettingsScreen> createState() => _TorrentSettingsScreenState();
}

class _TorrentSettingsScreenState extends State<TorrentSettingsScreen> {
  TorrentPrefs get _prefs => sl<TorrentPrefs>();

  /// Every tuning change goes to the running engine too (saved either way).
  Future<void> _push() => sl<TorrentService>().applyTuning(
    upload: _prefs.upload,
    connections: _prefs.connections,
    downloadLimitKb: _prefs.downloadLimitKb,
    uploadLimitKb: _prefs.uploadLimitKb,
  );

  Future<void> _pick(
    String title,
    List<(int, String)> options,
    int current,
    Future<void> Function(int) save,
  ) async {
    final picked = await showDialog<int>(
      context: context,
      builder: (ctx) => SimpleDialog(
        backgroundColor: AppColors.surface,
        title: Text(title, style: AppText.title),
        children: [
          for (final (value, label) in options)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, value),
              child: Row(
                children: [
                  Icon(
                    value == current
                        ? Icons.radio_button_checked
                        : Icons.radio_button_unchecked,
                    size: 18,
                    color: value == current
                        ? AppColors.accent
                        : AppColors.textTertiary,
                  ),
                  const SizedBox(width: 10),
                  Text(label, style: AppText.body),
                ],
              ),
            ),
        ],
      ),
    );
    if (picked == null) return;
    await save(picked);
    await _push();
    if (mounted) setState(() {});
  }

  /// Where magnets go. A blank answer is the engine in this app; anything else
  /// is a TorrServer address, tested before it is saved so a typo is caught
  /// here rather than on the next film.
  Future<void> _editServer() async {
    final controller = TextEditingController(text: _prefs.torrServerUrl);
    final saved = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: Text('TorrServer', style: AppText.title),
        content: TextField(
          controller: controller,
          autofocus: true,
          keyboardType: TextInputType.url,
          style: AppText.body,
          decoration: const InputDecoration(
            hintText: '192.168.1.5:8090',
            helperText: 'Leave empty to stream from this device',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, ''),
            child: const Text('Use this device'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, controller.text),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (saved == null || !mounted) return;
    final url = saved.trim();
    if (url.isNotEmpty) {
      final version = await TorrServerClient(sl<Dio>(), url).version();
      if (!mounted) return;
      if (version == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'No answer from that address. Saved anyway — check it when the '
              'box is awake.',
            ),
          ),
        );
      }
    }
    await _prefs.setTorrServerUrl(url);
    if (mounted) setState(() {});
  }

  static String _rate(int kb) => kb == 0
      ? 'No limit'
      : kb >= 1024
      ? '${kb ~/ 1024} MB/s'
      : '$kb KB/s';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: settingsAppBar(context.l10n.torrents),
      body: ListView(
        padding: const EdgeInsets.only(top: 4, bottom: 28),
        children: [
          SettingsSectionLabel(context.l10n.dataSection),
          SettingsCard(
            children: [
              SwitchListTile.adaptive(
                value: _prefs.allowMobileData,
                onChanged: (v) async {
                  await _prefs.setAllowMobileData(v);
                  if (mounted) setState(() {});
                },
                activeThumbColor: AppColors.accent,
                contentPadding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
                secondary: const Icon(
                  Icons.signal_cellular_alt_rounded,
                  color: AppColors.textSecondary,
                  size: 22,
                ),
                title: Text(
                  context.l10n.useMobileDataForTorrents,
                  style: AppText.headline.copyWith(
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.w500,
                    fontSize: 15,
                  ),
                ),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
            child: Text(
              context.l10n.torrentsOffWifiBlurb,
              style: AppText.caption,
            ),
          ),

          // ── Where the downloading happens ───────────────────────────────
          const SettingsSectionLabel('Downloading'),
          SettingsCard(
            children: [
              SettingsTile(
                icon: Icons.dns_outlined,
                title: 'TorrServer',
                subtitle: _prefs.usesTorrServer
                    ? _prefs.torrServerUrl
                    : 'This device (built-in engine)',
                onTap: _editServer,
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
            child: Text(
              'A TorrServer box on the network can take the magnets instead: '
              'it keeps downloading after the phone sleeps, and this app only '
              'opens its stream. Empty means the engine here does the work.',
              style: AppText.caption,
            ),
          ),

          // ── Engine tuning ────────────────────────────────────────────────
          const SettingsSectionLabel('Engine'),
          SettingsCard(
            children: [
              SettingsTile(
                icon: Icons.upload_rounded,
                title: 'Upload while streaming',
                subtitle: _prefs.upload
                    ? 'Peers give more to those who give'
                    : 'Nothing is sent after the last piece',
                trailing: Switch.adaptive(
                  value: _prefs.upload,
                  onChanged: (v) async {
                    await _prefs.setUpload(v);
                    await _push();
                    if (mounted) setState(() {});
                  },
                ),
              ),
              SettingsTile(
                icon: Icons.hub_outlined,
                title: 'Peer connections',
                subtitle: '${_prefs.connections} per torrent',
                onTap: () => _pick(
                  'Peer connections',
                  const [
                    (35, '35 · saving data'),
                    (75, '75 · slow networks'),
                    (150, '150 · phones (default)'),
                    (300, '300 · fast links'),
                  ],
                  _prefs.connections,
                  (v) => _prefs.setConnections(v),
                ),
              ),
              SettingsTile(
                icon: Icons.download_rounded,
                title: 'Download limit',
                subtitle: _rate(_prefs.downloadLimitKb),
                onTap: () => _pick(
                  'Download limit',
                  const [
                    (0, 'No limit'),
                    (512, '512 KB/s'),
                    (1024, '1 MB/s'),
                    (2048, '2 MB/s'),
                    (4096, '4 MB/s'),
                  ],
                  _prefs.downloadLimitKb,
                  (v) => _prefs.setDownloadLimitKb(v),
                ),
              ),
              SettingsTile(
                icon: Icons.upload_file_rounded,
                title: 'Upload limit',
                subtitle: _rate(_prefs.uploadLimitKb),
                onTap: () => _pick(
                  'Upload limit',
                  const [
                    (0, 'No limit'),
                    (128, '128 KB/s'),
                    (512, '512 KB/s'),
                    (1024, '1 MB/s'),
                    (2048, '2 MB/s'),
                  ],
                  _prefs.uploadLimitKb,
                  (v) => _prefs.setUploadLimitKb(v),
                ),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
            child: Text(
              'DHT, local peer discovery and port mapping stay on, and no '
              'encryption is required — the same engine settings VyseTV '
              'streams with.',
              style: AppText.caption,
            ),
          ),
        ],
      ),
    );
  }
}
