import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../l10n/l10n.dart';
import 'music_party.dart';

/// Starts a listening room, joins one, or leaves the one this device is in.
Future<void> showMusicPartySheet(BuildContext context, {MusicParty? party}) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _MusicPartySheet(party: party ?? MusicParty.instance),
    );

class _MusicPartySheet extends StatefulWidget {
  const _MusicPartySheet({required this.party});

  /// Injected for tests; the app passes its one [MusicParty].
  final MusicParty party;

  @override
  State<_MusicPartySheet> createState() => _MusicPartySheetState();
}

class _MusicPartySheetState extends State<_MusicPartySheet> {
  MusicParty get _party => widget.party;
  final _code = TextEditingController();
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _party.addListener(_changed);
  }

  @override
  void dispose() {
    _party.removeListener(_changed);
    _code.dispose();
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  Future<void> _run(Future<bool> Function() action) async {
    setState(() => _busy = true);
    await action();
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final session = _party.session;
    return SafeArea(
      child: Container(
        margin: const EdgeInsets.all(12),
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Listen together', style: AppText.title),
            const SizedBox(height: 4),
            Text(
              session == null
                  ? 'One device picks the music, everyone on the Wi-Fi hears '
                        'the same song at the same second.'
                  : session.isDj
                  ? 'This device is the DJ. Anyone with the code is a second '
                        'behind, never more.'
                  : 'Following the room. Your own controls are off until you '
                        'leave.',
              style: AppText.caption,
            ),
            const SizedBox(height: 14),
            if (session == null) ...[
              FilledButton.icon(
                onPressed: _busy ? null : () => _run(_party.host),
                icon: const Icon(Icons.volume_up_rounded),
                label: const Text('Start a room'),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _code,
                      keyboardType: TextInputType.number,
                      maxLength: 6,
                      style: AppText.body.copyWith(letterSpacing: 6),
                      decoration: InputDecoration(
                        labelText: 'Room code',
                        hintText: context.l10n.pairCodeExample,
                        counterText: '',
                        border: const OutlineInputBorder(),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  FilledButton(
                    onPressed: _busy
                        ? null
                        : () => _run(() => _party.join(_code.text)),
                    child: Text(context.l10n.connect),
                  ),
                ],
              ),
            ] else ...[
              if (session.isDj)
                Center(
                  child: Text(
                    session.code,
                    style: AppText.headline.copyWith(
                      fontSize: 34,
                      letterSpacing: 8,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              const SizedBox(height: 6),
              Text(
                session.room == null
                    ? 'Waiting for the song to be sent…'
                    : '${session.room!.title} — ${session.room!.artist}',
                textAlign: TextAlign.center,
                style: AppText.body,
              ),
              if (session.isDj)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    context.l10n.pairTypeCodeOnOtherDevice,
                    textAlign: TextAlign.center,
                    style: AppText.caption,
                  ),
                ),
              const SizedBox(height: 14),
              OutlinedButton.icon(
                onPressed: _busy
                    ? null
                    : () => _run(() async {
                        await _party.leave();
                        return true;
                      }),
                icon: const Icon(Icons.logout_rounded),
                label: const Text('Leave the room'),
              ),
            ],
            if (_party.error != null)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Text(
                  _party.error!,
                  style: AppText.caption.copyWith(color: AppColors.accent),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
