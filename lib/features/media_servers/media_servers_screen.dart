import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/media_server/media_server_models.dart';
import '../../core/media_server/server_brand.dart';
import '../../core/media_server/media_server_store.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../core/media_server/seerr_store.dart';
import '../../core/ui/settings_widgets.dart';
import '../settings/seerr_requests_screen.dart';
import '../../l10n/l10n.dart';
import 'media_server_all_screen.dart';
import 'media_server_home_screen.dart';
import 'plex_sign_in.dart';

/// Settings → Sources → Media servers: the Jellyfin/Emby servers this install
/// can stream from, and the form that adds one.
///
/// A server is one sign-in. The token it mints is kept in the keychain, so the
/// user signs in once and every browse screen reuses it until it is revoked.
class MediaServersScreen extends StatefulWidget {
  const MediaServersScreen({super.key});

  static Route<void> route() =>
      MaterialPageRoute(builder: (_) => const MediaServersScreen());

  @override
  State<MediaServersScreen> createState() => _MediaServersScreenState();
}

class _MediaServersScreenState extends State<MediaServersScreen> {
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    // Normally read at boot; this covers the screen being opened first, so it
    // can say it is still reading rather than "no server added yet".
    if (!MediaServerStore.loaded) unawaited(_readStoredServers());
  }

  Future<void> _readStoredServers() async {
    await MediaServerStore.load();
    if (mounted) setState(() {});
  }

  Future<void> _add() async {
    final entry = await showDialog<_NewServer>(
      context: context,
      builder: (_) => const _AddServerDialog(),
    );
    if (entry == null || !mounted) return;
    setState(() => _busy = true);
    try {
      final server = await MediaServerStore.connect(
        url: entry.url,
        username: entry.username,
        password: entry.password,
      );
      if (!mounted) return;
      await Navigator.push(context, MediaServerHomeScreen.route(server));
    } on MediaServerException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message), backgroundColor: AppColors.danger),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _addPlex() async {
    final device = await MediaServerStore.deviceId();
    if (!mounted) return;
    final picked = await PlexSignInDialog.show(context, deviceId: device);
    if (picked == null || !mounted) return;
    setState(() => _busy = true);
    try {
      final server = await MediaServerStore.addPlex(
        name: picked.server.name,
        url: picked.server.url,
        token: picked.token,
      );
      if (!mounted) return;
      await Navigator.push(context, MediaServerHomeScreen.route(server));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _remove(MediaServer server) async {
    final l10n = context.l10n;
    final sure = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: Text(l10n.mediaServerLeave, style: AppText.headline),
        content: Text(l10n.mediaServerLeaveConfirm, style: AppText.body),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l10n.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l10n.delete),
          ),
        ],
      ),
    );
    if (sure != true) return;
    final problem = await MediaServerStore.remove(server.id);
    if (problem != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(problem), backgroundColor: AppColors.danger),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Scaffold(
      appBar: settingsAppBar(l10n.mediaServers),
      body: ValueListenableBuilder<List<MediaServer>>(
        valueListenable: MediaServerStore.servers,
        builder: (context, servers, _) => ListView(
          padding: const EdgeInsets.only(bottom: 32),
          children: [
            SettingsSectionLabel(l10n.mediaServers, first: true),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
              child: Text(l10n.mediaServersBlurb, style: AppText.caption),
            ),
            if (!MediaServerStore.loaded)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                child: Text(l10n.mediaServerPending, style: AppText.caption),
              )
            else if (servers.isEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                child: Text(l10n.mediaServerNotSetUp, style: AppText.caption),
              )
            else
              SettingsCard(
                children: [
                  for (final server in servers)
                    SettingsTile(
                      icon: Icons.dns_rounded,
                      leading: ServerBrandMark(server.kind, size: 30),
                      title: server.name.isEmpty ? server.host : server.name,
                      subtitle: [
                        ServerBrand.of(server.kind).name,
                        server.userName,
                        if (server.version.isNotEmpty) server.version,
                      ].join(' · '),
                      subtitleMaxLines: 1,
                      onTap: () => Navigator.push(
                        context,
                        MediaServerHomeScreen.route(server),
                      ),
                      trailing: IconButton(
                        tooltip: l10n.mediaServerLeave,
                        icon: const Icon(Icons.delete_outline_rounded),
                        onPressed: () => _remove(server),
                      ),
                    ),
                ],
              ),
            if (servers.length > 1)
              SettingsCard(
                children: [
                  SettingsTile(
                    icon: Icons.apps_rounded,
                    iconAccent: true,
                    title: 'All servers',
                    subtitle:
                        'Continue watching and search across all '
                        '${servers.length}',
                    subtitleMaxLines: 1,
                    onTap: () => Navigator.push(
                      context,
                      MediaServerAllScreen.route(servers: servers),
                    ),
                  ),
                ],
              ),
            if (_busy)
              const _Connecting()
            else
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    FilledButton.icon(
                      onPressed: _add,
                      icon: const Icon(Icons.add_rounded),
                      label: Text(l10n.mediaServerAdd),
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      onPressed: _addPlex,
                      icon: const Icon(Icons.play_arrow_rounded),
                      label: Text(l10n.mediaServerPlexSignIn),
                    ),
                  ],
                ),
              ),
            SettingsSectionLabel('Requests', first: false),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Text(
                'Ask an Overseerr or Jellyseerr instance for something and '
                'follow what you asked for.',
                style: AppText.caption,
              ),
            ),
            ValueListenableBuilder<String>(
              valueListenable: SeerrStore.address,
              builder: (context, addr, _) => SettingsCard(
                children: [
                  SettingsTile(
                    icon: Icons.playlist_add_check_rounded,
                    iconAccent: true,
                    title: 'Overseerr / Jellyseerr',
                    subtitle: addr.isEmpty ? 'Not connected' : addr,
                    subtitleMaxLines: 1,
                    onTap: () =>
                        Navigator.push(context, SeerrRequestsScreen.route()),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Signing in is a probe, an authentication and a keychain write: the screen
/// says what it is doing instead of leaving the button spinning.
class _Connecting extends StatelessWidget {
  const _Connecting();

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l10n.mediaServerConnecting, style: AppText.body),
                const SizedBox(height: 2),
                Text(l10n.mediaServerConnectingHint, style: AppText.caption),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _NewServer {
  const _NewServer(this.url, this.username, this.password);
  final String url;
  final String username;
  final String password;
}

class _AddServerDialog extends StatefulWidget {
  const _AddServerDialog();

  @override
  State<_AddServerDialog> createState() => _AddServerDialogState();
}

class _AddServerDialogState extends State<_AddServerDialog> {
  final _url = TextEditingController();
  final _user = TextEditingController();
  final _pass = TextEditingController();
  String? _problem;

  @override
  void dispose() {
    for (final c in [_url, _user, _pass]) {
      c.dispose();
    }
    super.dispose();
  }

  void _done() {
    final url = _url.text.trim();
    if (url.isEmpty) {
      setState(() => _problem = context.l10n.mediaServerAddress);
      return;
    }
    Navigator.pop(context, _NewServer(url, _user.text.trim(), _pass.text));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return AlertDialog(
      backgroundColor: AppColors.surface,
      title: Text(l10n.mediaServerAdd, style: AppText.headline),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _url,
              keyboardType: TextInputType.url,
              autocorrect: false,
              decoration: InputDecoration(
                labelText: l10n.mediaServerAddress,
                hintText: l10n.mediaServerAddressHint,
              ),
            ),
            TextField(
              controller: _user,
              autocorrect: false,
              decoration: InputDecoration(labelText: l10n.usenetUsername),
            ),
            TextField(
              controller: _pass,
              obscureText: true,
              decoration: InputDecoration(labelText: l10n.password),
            ),
            if (_problem case final p?)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(
                  p,
                  style: AppText.caption.copyWith(color: AppColors.danger),
                ),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.cancel),
        ),
        TextButton(onPressed: _done, child: Text(l10n.mediaServerSignIn)),
      ],
    );
  }
}
