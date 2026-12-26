import 'package:flutter/material.dart';

import '../../core/media_server/media_server_models.dart';
import '../../core/media_server/media_server_store.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../core/ui/settings_widgets.dart';
import '../../l10n/l10n.dart';
import 'media_server_home_screen.dart';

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
            if (servers.isEmpty)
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
                      iconAccent: true,
                      title: server.name.isEmpty ? server.host : server.name,
                      subtitle: server.version.isEmpty
                          ? '${server.userName} · ${server.url}'
                          : '${server.userName} · ${server.host} · ${server.version}',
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
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              child: FilledButton.icon(
                onPressed: _busy ? null : _add,
                icon: _busy
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.add_rounded),
                label: Text(l10n.mediaServerAdd),
              ),
            ),
          ],
        ),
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
    Navigator.pop(
      context,
      _NewServer(url, _user.text.trim(), _pass.text),
    );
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
                hintText: 'https://media.example.com:8096',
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
