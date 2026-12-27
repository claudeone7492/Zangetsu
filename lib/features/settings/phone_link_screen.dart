import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../core/phone_link/phone_link_registry.dart';
import '../../core/phone_link/phone_link_server.dart';
import '../../core/phone_link/phone_link_transfer.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../core/ui/settings_widgets.dart';
import '../../l10n/l10n.dart';

/// Edit this device's settings from a phone, over the same Wi-Fi.
///
/// The TV runs the page, so the phone needs nothing installed: point a camera
/// at the code, or type the address, and the browser takes over. The other half
/// of the screen copies another device's setup the same way.
class PhoneLinkScreen extends StatefulWidget {
  const PhoneLinkScreen({super.key});

  @override
  State<PhoneLinkScreen> createState() => _PhoneLinkScreenState();
}

class _PhoneLinkScreenState extends State<PhoneLinkScreen> {
  PhoneLinkServer? _server;
  List<String> _addresses = const [];
  String? _error;

  String get _deviceName => Platform.isAndroid ? 'Android device' : 'This device';

  @override
  void dispose() {
    _server?.stop();
    super.dispose();
  }

  Future<void> _start() async {
    setState(() => _error = null);
    final server = PhoneLinkServer(
      settings: phoneLinkSettings(),
      deviceName: _deviceName,
    );
    try {
      await server.start();
    } catch (e) {
      setState(() => _error = 'Could not start the page: $e');
      await server.stop();
      return;
    }
    final addresses = await PhoneLinkServer.addresses(onPort: server.boundPort);
    if (!mounted) {
      await server.stop();
      return;
    }
    setState(() {
      _server = server;
      _addresses = addresses;
    });
  }

  Future<void> _stop() async {
    final server = _server;
    setState(() {
      _server = null;
      _addresses = const [];
    });
    await server?.stop();
  }

  @override
  Widget build(BuildContext context) {
    final server = _server;
    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: settingsAppBar('Edit on your phone'),
      body: ListView(
        padding: const EdgeInsets.only(top: 8, bottom: 28),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: Text(
              'Change this device\'s settings from your phone, on the same '
              'Wi-Fi. Nothing goes through a server, and no account is used.',
              style: AppText.caption,
            ),
          ),
          if (server == null)
            SettingsCard(
              children: [
                SettingsTile(
                  icon: Icons.qr_code_2_rounded,
                  title: 'Show the link code',
                  subtitle: 'Opens a page on this device for your phone',
                  onTap: _start,
                ),
              ],
            )
          else
            _liveCard(server),
          const SettingsSectionLabel('Or copy a setup from another device'),
          SettingsCard(
            children: [
              SettingsTile(
                icon: Icons.download_rounded,
                title: 'Copy another device\'s setup',
                subtitle: 'Theme, font and playback settings, over the Wi-Fi',
                onTap: _copyFromAnother,
              ),
            ],
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: Text(
                _error!,
                style: AppText.caption.copyWith(color: AppColors.accent),
              ),
            ),
        ],
      ),
    );
  }

  Widget _liveCard(PhoneLinkServer server) {
    final port = server.boundPort;
    final qr = _addresses.isEmpty ? 'http://127.0.0.1:$port' : _addresses.first;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SettingsSectionLabel('Waiting for your phone'),
        SettingsCard(
          children: [
            Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  Container(
                    color: Colors.white,
                    padding: const EdgeInsets.all(10),
                    child: QrImageView(data: qr, size: 156),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    server.code,
                    style: AppText.headline.copyWith(
                      fontSize: 34,
                      letterSpacing: 8,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    context.l10n.pairTypeCodeOnOtherDevice,
                    textAlign: TextAlign.center,
                    style: AppText.caption,
                  ),
                ],
              ),
            ),
            ValueListenableBuilder<bool>(
              valueListenable: server.phoneConnected,
              builder: (context, connected, _) => SettingsTile(
                icon: connected
                    ? Icons.phonelink_rounded
                    : Icons.hourglass_bottom_rounded,
                title: connected
                    ? context.l10n.connected
                    : context.l10n.pairLookingForDevice,
                subtitle: _addressLine(port),
              ),
            ),
            ValueListenableBuilder<String?>(
              valueListenable: server.lastChange,
              builder: (context, change, _) => change == null
                  ? const SizedBox.shrink()
                  : SettingsTile(
                      icon: Icons.check_circle_outline_rounded,
                      title: change,
                      subtitle: 'Changed from your phone',
                    ),
            ),
            SettingsTile(
              icon: Icons.content_copy_rounded,
              title: 'Copy the address',
              subtitle: _addresses.isEmpty
                  ? 'http://<this device>:$port'
                  : _addresses.first,
              onTap: () async {
                final first = _addresses.isEmpty
                    ? 'http://127.0.0.1:$port'
                    : _addresses.first;
                await Clipboard.setData(ClipboardData(text: first));
                if (!mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Copied $first')),
                );
              },
            ),
            SettingsTile(
              icon: Icons.close_rounded,
              title: context.l10n.cancel,
              onTap: _stop,
            ),
          ],
        ),
      ],
    );
  }

  /// Where the phone should go. The Wi-Fi address comes from the interface
  /// list; loopback is listed last and only helps on the device itself.
  String _addressLine(int port) {
    if (_addresses.isEmpty) return 'Open http://<this device>:$port';
    return 'Open ${_addresses.first} on your phone';
  }

  Future<void> _copyFromAnother() async {
    final addressCtrl = TextEditingController();
    final codeCtrl = TextEditingController();
    final bundle = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Copy another device\'s setup'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: addressCtrl,
              keyboardType: TextInputType.url,
              decoration: const InputDecoration(
                labelText: 'Address',
                hintText: '192.168.1.20:46010',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: codeCtrl,
              keyboardType: TextInputType.number,
              maxLength: 6,
              decoration: InputDecoration(
                labelText: 'Code',
                hintText: context.l10n.pairCodeExample,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(context.l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(context.l10n.connect),
          ),
        ],
      ),
    );
    final address = addressCtrl.text;
    final code = codeCtrl.text;
    addressCtrl.dispose();
    codeCtrl.dispose();
    if (bundle != true || !mounted) return;

    try {
      final pulled = await PhoneLinkTransfer.pull(address: address, code: code);
      final applied = await pulled.applyTo(phoneLinkSettings());
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            applied == 0
                ? 'Nothing on that device matched a setting here.'
                : 'Copied $applied ${applied == 1 ? 'setting' : 'settings'} from ${pulled.device}.',
          ),
        ),
      );
    } on PhoneLinkTransferError catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    }
  }
}
