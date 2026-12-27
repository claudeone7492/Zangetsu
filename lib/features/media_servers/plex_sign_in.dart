import 'dart:async';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/media_server/plex_client.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../l10n/l10n.dart';

/// Plex's four-character PIN, then the account's servers.
///
/// Plex has no username and password the app may hold: the user approves a code
/// on any signed-in device and plex.tv hands back an account token. That token
/// is valid on every server the account can see, which is why one approval adds
/// however many servers the account has.
class PlexSignInDialog extends StatefulWidget {
  const PlexSignInDialog({
    super.key,
    required this.deviceId,
    this.requestPin,
    this.poll,
    this.listServers,
  });

  final String deviceId;

  /// Injected in tests so no request leaves the phone.
  final Future<PlexPin> Function()? requestPin;
  final Future<String?> Function(int id)? poll;
  final Future<List<PlexServerRef>> Function(String token)? listServers;

  /// The picked server and the account token, or null if the user backed out.
  static Future<({PlexServerRef server, String token})?> show(
    BuildContext context, {
    required String deviceId,
    Future<PlexPin> Function()? requestPin,
    Future<String?> Function(int id)? poll,
    Future<List<PlexServerRef>> Function(String token)? listServers,
  }) => showDialog<({PlexServerRef server, String token})>(
    context: context,
    barrierDismissible: false,
    builder: (_) => PlexSignInDialog(
      deviceId: deviceId,
      requestPin: requestPin,
      poll: poll,
      listServers: listServers,
    ),
  );

  @override
  State<PlexSignInDialog> createState() => _PlexSignInDialogState();
}

class _PlexSignInDialogState extends State<PlexSignInDialog> {
  static const _every = Duration(seconds: 2);
  static const _giveUpAfter = Duration(minutes: 5);

  PlexPin? _pin;
  String? _problem;
  String? _token;
  List<PlexServerRef>? _servers;
  Timer? _poll;

  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void dispose() {
    _poll?.cancel();
    super.dispose();
  }

  Future<void> _start() async {
    try {
      final pin = await (widget.requestPin ??
          () => PlexClient.requestPin(deviceId: widget.deviceId))();
      if (!mounted) return;
      setState(() => _pin = pin);
      var waited = Duration.zero;
      _poll = Timer.periodic(_every, (timer) async {
        waited += _every;
        if (waited > _giveUpAfter) {
          timer.cancel();
          if (mounted) setState(() => _problem = context.l10n.plexExpired);
          return;
        }
        final token = await (widget.poll ??
            () => PlexClient.pollPin(
              id: pin.id,
              deviceId: widget.deviceId,
            ))(pin.id);
        if (token == null || !mounted) return;
        timer.cancel();
        await _found(token);
      });
    } on Exception catch (e) {
      if (!mounted) return;
      setState(() => _problem = e.toString());
    }
  }

  Future<void> _found(String token) async {
    try {
      final servers = await (widget.listServers ??
          () => PlexClient.servers(
            token: token,
            deviceId: widget.deviceId,
          ))(token);
      if (!mounted) return;
      if (servers.isEmpty) {
        setState(() => _problem = context.l10n.plexNoServers);
        return;
      }
      if (servers.length == 1) {
        Navigator.pop(context, (server: servers.first, token: token));
        return;
      }
      setState(() {
        _token = token;
        _servers = servers;
      });
    } on Exception catch (e) {
      if (!mounted) return;
      setState(() => _problem = e.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final pin = _pin;
    final servers = _servers;
    return AlertDialog(
      backgroundColor: AppColors.surface,
      title: Text(l10n.mediaServerPlexSignIn, style: AppText.headline),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (servers != null) ...[
            Text(l10n.plexPickServer, style: AppText.body),
            const SizedBox(height: 8),
            for (final server in servers)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.dns_rounded),
                title: Text(server.name, style: AppText.body),
                subtitle: Text(server.url, style: AppText.caption),
                onTap: () => Navigator.pop(context, (
                  server: server,
                  token: _token ?? '',
                )),
              ),
          ] else ...[
            if (pin == null && _problem == null)
              Row(
                children: [
                  const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                  const SizedBox(width: 12),
                  Text(l10n.plexWaiting, style: AppText.caption),
                ],
              ),
            if (pin != null) ...[
              Text(l10n.plexCode, style: AppText.caption),
              const SizedBox(height: 6),
              SelectableText(
                pin.code,
                style: AppText.title.copyWith(
                  fontSize: 28,
                  letterSpacing: 6,
                ),
              ),
              const SizedBox(height: 10),
              TextButton.icon(
                onPressed: () => launchUrl(
                  pin.link,
                  mode: LaunchMode.externalApplication,
                ),
                icon: const Icon(Icons.open_in_new_rounded, size: 18),
                label: Text(l10n.plexOpen),
              ),
              const SizedBox(height: 4),
              Row(
                children: [
                  const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                  const SizedBox(width: 10),
                  Text(l10n.plexWaiting, style: AppText.caption),
                ],
              ),
            ],
          ],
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
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.cancel),
        ),
      ],
    );
  }
}
