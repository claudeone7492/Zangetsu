import 'package:flutter/material.dart';

import '../../core/di/injector.dart';
import '../../core/telegram/telegram_prefs.dart';
import '../../core/telegram/telegram_proxy.dart';
import '../../core/telegram/telegram_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../l10n/l10n.dart';
import 'telegram_sign_in.dart';

/// The Telegram options box: who the viewer is signed in as, the proxy, and
/// the app key.
///
/// Ported from VyseTV's `TgOptions`. Modelled on Telegram's own client settings
/// because that is what these rows configure: a session, the network it goes
/// out through, and the `api_id`/`api_hash` pair that identifies the app.
class TgOptions extends StatefulWidget {
  const TgOptions({super.key, required this.service, this.inBox = false});

  final TelegramService service;

  /// True inside the dialog, where signing in happens on the Telegram screen
  /// behind it rather than from this box.
  final bool inBox;

  @override
  State<TgOptions> createState() => _TgOptionsState();
}

class _TgOptionsState extends State<TgOptions> {
  String _auth = 'idle';
  bool _busy = false;

  TelegramPrefs get _prefs => sl<TelegramPrefs>();

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    final state = await widget.service.authState();
    if (!mounted) return;
    setState(() => _auth = state);
  }

  Future<void> _saveProxy(TgProxy? proxy) async {
    await _prefs.saveProxy(proxy?.link);
    setState(() => _busy = true);
    try {
      await widget.service.setProxy(proxy);
    } catch (_) {
      // TDLib may not be running yet on a cold start; the link is saved and is
      // applied again next time the client is up.
    }
    if (!mounted) return;
    setState(() => _busy = false);
  }

  Future<void> _editProxy() async {
    final current = TgProxy.fromLink(_prefs.proxyLink);
    final answer = await _askProxy(context, current: current);
    if (answer == null) return;
    await _saveProxy(answer is TgRemove ? null : answer as TgProxy);
  }

  Future<void> _editAppKey() async {
    final answer = await _askAppKey(
      context,
      apiId: _prefs.apiId,
      apiHash: _prefs.apiHash,
    );
    if (answer == null) return;
    if (answer == _appKeyCleared) {
      await _prefs.saveCredentials('', '');
      return;
    }
    final (id, hash) = answer as (String, String);
    await _prefs.saveCredentials(id, hash);
    try {
      await widget.service.setCredentials(id, hash);
    } catch (_) {
      // The native side picks the pair up when it next starts.
    }
    await _refresh();
    if (mounted) setState(() {});
  }

  Future<void> _signOut() async {
    setState(() => _busy = true);
    await widget.service.signOut();
    await _refresh();
    if (!mounted) return;
    setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final proxy = TgProxy.fromLink(_prefs.proxyLink);
    final hasKey = _prefs.apiId.isNotEmpty && _prefs.apiHash.isNotEmpty;
    final signedIn = _auth == 'ready';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _TgRow(
          icon: Icons.person_outline_rounded,
          title: signedIn ? l10n.telegramSignedIn : l10n.telegramNotSignedIn,
          body: signedIn
              ? l10n.telegramSignInOnThisDevice
              : hasKey
              ? l10n.telegramSignInHint
              : l10n.telegramAppKeyRequired,
          button: signedIn
              ? _TgButton(
                  label: l10n.telegramSignOut,
                  icon: Icons.logout_rounded,
                  onTap: _busy ? null : _signOut,
                )
              : null,
        ),
        const SizedBox(height: 12),
        _TgRow(
          icon: Icons.vpn_lock_rounded,
          title: proxy?.label ?? l10n.telegramProxyNone,
          body: proxy == null
              ? l10n.telegramProxyNoneBody
              : l10n.telegramProxyActive,
          button: _TgButton(
            label: proxy == null ? l10n.telegramProxyAdd : l10n.change,
            icon: proxy == null ? Icons.add_rounded : Icons.edit_rounded,
            onTap: _busy ? null : _editProxy,
          ),
        ),
        const SizedBox(height: 12),
        _TgRow(
          icon: Icons.key_rounded,
          title: hasKey ? l10n.telegramAppKeyOwn : l10n.telegramAppKey,
          body: hasKey ? l10n.telegramAppKeyOwnBody : l10n.telegramAppKeyBody,
          button: _TgButton(
            label: hasKey ? l10n.change : l10n.telegramAppKeyAdd,
            icon: Icons.key_rounded,
            onTap: _busy ? null : _editAppKey,
          ),
        ),
      ],
    );
  }
}

/// The Options box of the Telegram tab.
Future<void> showTelegramOptions(
  BuildContext context, {
  required TelegramService service,
}) => showDialog<void>(
  context: context,
  builder: (ctx) => AlertDialog(
    title: Text(ctx.l10n.telegramOptions),
    content: SizedBox(
      width: 480,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TgOptions(service: service, inBox: true),
            const SizedBox(height: 12),
            TelegramSignInCard(
              service: service,
              prefs: sl<TelegramPrefs>(),
              onSignedIn: () => Navigator.of(ctx).pop(),
            ),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(ctx).pop(),
        child: Text(ctx.l10n.done),
      ),
    ],
  ),
);

/// What the proxy dialog answers when the proxy is to be removed.
class TgRemove {
  const TgRemove();
}

/// Asks for a proxy link. Returns a [TgProxy], [TgRemove], or null (cancelled).
Future<Object?> _askProxy(BuildContext context, {TgProxy? current}) =>
    showDialog<Object>(
      context: context,
      builder: (_) => _ProxyDialog(current: current),
    );

class _ProxyDialog extends StatefulWidget {
  const _ProxyDialog({this.current});

  final TgProxy? current;

  @override
  State<_ProxyDialog> createState() => _ProxyDialogState();
}

class _ProxyDialogState extends State<_ProxyDialog> {
  final TextEditingController _link = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _link.dispose();
    super.dispose();
  }

  void _save() {
    final proxy = TgProxy.parse(_link.text);
    if (proxy == null) {
      setState(() => _error = context.l10n.telegramProxyInvalid);
      return;
    }
    Navigator.of(context).pop(proxy);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return AlertDialog(
      title: Text(l10n.telegramProxy),
      content: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _link,
              autofocus: true,
              decoration: InputDecoration(
                hintText: l10n.telegramProxyHint,
                errorText: _error,
                border: const OutlineInputBorder(),
              ),
              onSubmitted: (_) => _save(),
            ),
          ],
        ),
      ),
      actions: [
        if (widget.current != null)
          TextButton(
            onPressed: () => Navigator.of(context).pop(const TgRemove()),
            child: Text(l10n.remove),
          ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
        FilledButton(onPressed: _save, child: Text(l10n.save)),
      ],
    );
  }
}

/// The "app key was cleared" answer.
const Object _appKeyCleared = Object();

/// Asks for the `api_id`/`api_hash` pair. Returns the pair, [_appKeyCleared],
/// or null (cancelled).
Future<Object?> _askAppKey(
  BuildContext context, {
  required String apiId,
  required String apiHash,
}) => showDialog<Object>(
  context: context,
  builder: (_) => _AppKeyDialog(apiId: apiId, apiHash: apiHash),
);

class _AppKeyDialog extends StatefulWidget {
  const _AppKeyDialog({required this.apiId, required this.apiHash});

  final String apiId;
  final String apiHash;

  @override
  State<_AppKeyDialog> createState() => _AppKeyDialogState();
}

class _AppKeyDialogState extends State<_AppKeyDialog> {
  late final TextEditingController _id = TextEditingController(text: widget.apiId);
  late final TextEditingController _hash = TextEditingController(
    text: widget.apiHash,
  );
  String? _error;

  @override
  void dispose() {
    _id.dispose();
    _hash.dispose();
    super.dispose();
  }

  void _save() {
    final id = _id.text.trim();
    final hash = _hash.text.trim();
    if (id.isEmpty && hash.isEmpty) {
      Navigator.of(context).pop(_appKeyCleared);
      return;
    }
    if (int.tryParse(id) == null || hash.length != 32) {
      setState(() => _error = context.l10n.telegramAppKeyInvalid);
      return;
    }
    Navigator.of(context).pop((id, hash));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return AlertDialog(
      title: Text(l10n.telegramAppKey),
      content: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n.telegramAppKeyBody,
              style: AppText.caption.copyWith(color: AppColors.textSecondary),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _id,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'api_id',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _hash,
              decoration: InputDecoration(
                labelText: 'api_hash',
                errorText: _error,
                border: const OutlineInputBorder(),
              ),
              onSubmitted: (_) => _save(),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
        FilledButton(onPressed: _save, child: Text(l10n.save)),
      ],
    );
  }
}

class _TgRow extends StatelessWidget {
  const _TgRow({
    required this.icon,
    required this.title,
    required this.body,
    this.button,
  });

  final IconData icon;
  final String title;
  final String body;
  final Widget? button;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: AppColors.surface2.withValues(alpha: .5),
      borderRadius: BorderRadius.circular(16),
    ),
    child: Padding(
      padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
      child: Row(
        children: [
          Icon(icon, size: 22, color: AppColors.textSecondary),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: AppText.body.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 3),
                Text(
                  body,
                  style: AppText.caption.copyWith(
                    color: AppColors.textSecondary,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
          if (button != null) ...[const SizedBox(width: 8), button!],
        ],
      ),
    ),
  );
}

class _TgButton extends StatelessWidget {
  const _TgButton({required this.label, required this.icon, this.onTap});

  final String label;
  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => TextButton.icon(
    onPressed: onTap,
    icon: Icon(icon, size: 18),
    label: Text(label),
  );
}
