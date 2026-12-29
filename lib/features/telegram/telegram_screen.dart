import 'package:flutter/material.dart';

import '../../core/di/injector.dart';
import '../../core/telegram/telegram_prefs.dart';
import '../../core/telegram/telegram_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../l10n/l10n.dart';
import 'telegram_chat_page.dart';
import 'telegram_settings.dart';
import 'telegram_sign_in.dart';

/// The Telegram tab: which channels are saved, and the way into each one.
///
/// Public channels work with no login and no native library: the Dart web
/// client reads the preview page. A channel added here is saved, and the
/// native bridge takes over automatically on a build that links TDLib.
class TelegramScreen extends StatefulWidget {
  const TelegramScreen({super.key});

  @override
  State<TelegramScreen> createState() => _TelegramScreenState();
}

class _TelegramScreenState extends State<TelegramScreen> {
  final TextEditingController _controller = TextEditingController();
  final TelegramService _service = sl<TelegramService>();

  /// Whether this build has the TDLib client at all. Both the sign-in card and
  /// the options box are about that client; without it neither is drawn.
  bool _native = false;

  TelegramPrefs get _prefs => sl<TelegramPrefs>();

  @override
  void initState() {
    super.initState();
    _prefs.addListener(_onPrefs);
    _loadNative();
  }

  Future<void> _loadNative() async {
    final available = await _service.nativeAvailable();
    if (!mounted) return;
    setState(() => _native = available);
  }

  void _onPrefs() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _prefs.removeListener(_onPrefs);
    _controller.dispose();
    super.dispose();
  }

  Future<void> _add(String raw) async {
    final channel = await _prefs.addChannel(raw);
    if (!mounted) return;
    if (channel == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.telegramInvalidChannel)),
      );
      return;
    }
    _controller.clear();
    if (mounted) setState(() {});
  }

  Future<void> _remove(String channel) async {
    await _prefs.removeChannel(channel);
    if (mounted) setState(() {});
  }

  void _openChat(String channel) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => TelegramChatPage(channel: channel, service: _service),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final channels = _prefs.allChannels;
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.telegram),
        actions: [
          if (_native)
            IconButton(
              tooltip: l10n.telegramOptions,
              icon: const Icon(Icons.more_vert_rounded),
              onPressed: () => showTelegramOptions(context, service: _service),
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: [
          Text(
            l10n.telegramSubtitle,
            style: AppText.caption.copyWith(color: AppColors.textSecondary),
          ),
          const SizedBox(height: 12),
          if (_native)
            TelegramSignInCard(
              service: _service,
              prefs: _prefs,
              onSignedIn: () {
                final channel = channels.isEmpty ? null : channels.first;
                if (channel != null) _openChat(channel);
              },
            ),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _controller,
                  decoration: InputDecoration(
                    hintText: l10n.telegramChannelHint,
                    isDense: true,
                    border: const OutlineInputBorder(),
                  ),
                  textInputAction: TextInputAction.go,
                  onSubmitted: _add,
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(
                onPressed: () => _add(_controller.text),
                child: Text(l10n.telegramAddChannel),
              ),
            ],
          ),
          if (channels.isNotEmpty) ...[
            const SizedBox(height: 16),
            for (final channel in channels)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const CircleAvatar(
                  child: Icon(Icons.send_rounded, size: 18),
                ),
                title: Text(channel, style: AppText.body),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => _openChat(channel),
                onLongPress: _prefs.channels.contains(channel)
                    ? () => _remove(channel)
                    : null,
              ),
          ],
          const SizedBox(height: 16),
          Text(
            l10n.telegramPrivateHint,
            style: AppText.caption.copyWith(color: AppColors.textSecondary),
          ),
        ],
      ),
    );
  }
}
