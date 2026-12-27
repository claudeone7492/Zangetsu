import 'package:flutter/material.dart';

import '../../auth/auth_cubit.dart';
import '../../../core/di/injector.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text.dart';
import '../watch_together_controller.dart';
import 'party_voice.dart';

/// Voice for the party: join/leave, mic, deafen, push to talk, and one volume
/// per person. Also where the LiveKit token source is set, because this app has
/// no account server to hand out tokens the way VyseTV's does.
void showPartyVoiceSheet(
  BuildContext context,
  WatchTogetherController controller,
) {
  showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (_) => _PartyVoiceSheet(controller: controller),
  );
}

class _PartyVoiceSheet extends StatefulWidget {
  const _PartyVoiceSheet({required this.controller});

  final WatchTogetherController controller;

  @override
  State<_PartyVoiceSheet> createState() => _PartyVoiceSheetState();
}

class _PartyVoiceSheetState extends State<_PartyVoiceSheet> {
  late final _endpoint = TextEditingController(text: PartyVoice.endpoint);
  late final _url = TextEditingController(text: PartyVoice.fallbackUrl);
  late final _token = TextEditingController(text: PartyVoice.fallbackToken);
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    PartyVoice.loadSettings().then((_) {
      if (!mounted) return;
      setState(() {
        _endpoint.text = PartyVoice.endpoint ?? '';
        _url.text = PartyVoice.fallbackUrl ?? '';
        _token.text = PartyVoice.fallbackToken ?? '';
      });
    });
  }

  @override
  void dispose() {
    _endpoint.dispose();
    _url.dispose();
    _token.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    await PartyVoice.saveTokenSource(
      endpoint: _endpoint.text,
      url: _url.text,
      token: _token.text,
    );
    if (mounted) setState(() => _error = null);
  }

  Future<void> _join() async {
    final room = widget.controller.room;
    if (room == null) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final uid = sl<AuthCubit>().state.user?.id ?? 'me';
      await PartyVoice.join(roomId: room.code, identity: uid);
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: Listenable.merge([
      PartyVoice.state,
      PartyVoice.micOn,
      PartyVoice.deafened,
      PartyVoice.noMic,
      PartyVoice.pushToTalk,
      PartyVoice.inCall,
    ]),
    builder: (context, _) {
      final state = PartyVoice.state.value;
      final on = state == VoiceState.on;
      return Container(
        decoration: const BoxDecoration(
          color: Color(0xE6121212),
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 12, 4),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Party voice',
                        style: AppText.title.copyWith(color: Colors.white),
                      ),
                    ),
                    if (on)
                      TextButton.icon(
                        onPressed: PartyVoice.leave,
                        icon: const Icon(
                          Icons.call_end_rounded,
                          color: Colors.redAccent,
                        ),
                        label: const Text(
                          'Leave',
                          style: TextStyle(color: Colors.redAccent),
                        ),
                      ),
                  ],
                ),
              ),
              if (!PartyVoice.configured)
                _tokenSourceForm()
              else if (!on) ...[
                _row(
                  icon: Icons.phone_in_talk_outlined,
                  title: state == VoiceState.connecting
                      ? 'Connecting…'
                      : 'Join voice',
                  subtitle: _busy
                      ? 'Talking to the token source…'
                      : 'Uses the LiveKit source you set below',
                  onTap: _busy || state != VoiceState.off ? null : _join,
                ),
                _tokenSourceForm(collapsed: true),
              ] else ...[
                _row(
                  icon: PartyVoice.micOn.value
                      ? Icons.mic_rounded
                      : Icons.mic_off_rounded,
                  title: PartyVoice.noMic.value
                      ? 'No microphone on this device'
                      : (PartyVoice.micOn.value ? 'Mic on' : 'Mic off'),
                  subtitle: PartyVoice.pushToTalk.value
                      ? 'Push to talk: hold the talk button'
                      : 'Tap to toggle',
                  onTap: PartyVoice.noMic.value ? null : PartyVoice.toggleMic,
                ),
                _row(
                  icon: PartyVoice.deafened.value
                      ? Icons.headset_off_rounded
                      : Icons.headset_rounded,
                  title: PartyVoice.deafened.value ? 'Deafened' : 'Hearing',
                  subtitle: PartyVoice.deafened.value
                      ? 'Nobody is audible'
                      : 'Tap to mute everyone and your mic',
                  onTap: PartyVoice.toggleDeafen,
                ),
                _row(
                  icon: Icons.front_hand_outlined,
                  title: 'Push to talk',
                  subtitle: PartyVoice.pushToTalk.value
                      ? 'Hold ${PartyVoice.pttKey.value.keyLabel} to speak'
                      : 'Mic stays open all the time',
                  trailing: Switch(
                    value: PartyVoice.pushToTalk.value,
                    onChanged: (v) => PartyVoice.setPushToTalk(v),
                  ),
                ),
                _row(
                  icon: Icons.graphic_eq_rounded,
                  title: 'Noise suppression',
                  subtitle: 'Echo cancellation and gain follow it',
                  trailing: Switch(
                    value: PartyVoice.noiseSuppression.value,
                    onChanged: (v) =>
                        PartyVoice.setProcessing(noise: v, echo: v, gain: v),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 6),
                  child: Text(
                    'IN THE CALL',
                    style: AppText.overline.copyWith(
                      color: AppColors.textTertiary,
                      letterSpacing: 1.2,
                    ),
                  ),
                ),
                for (final e in PartyVoice.inCall.value.entries)
                  _person(e.key, e.value),
              ],
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
                  child: Text(
                    _error!,
                    style: AppText.caption.copyWith(color: Colors.redAccent),
                  ),
                ),
              const SizedBox(height: 12),
            ],
          ),
        ),
      );
    },
  );

  Widget _row({
    required IconData icon,
    required String title,
    String? subtitle,
    Widget? trailing,
    VoidCallback? onTap,
  }) => ListTile(
    leading: Icon(icon, color: Colors.white70),
    title: Text(title, style: AppText.body.copyWith(color: Colors.white)),
    subtitle: subtitle == null
        ? null
        : Text(
            subtitle,
            style: AppText.caption.copyWith(color: AppColors.textTertiary),
          ),
    trailing: trailing,
    onTap: onTap,
  );

  Widget _person(String id, bool micOn) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 2),
    child: Row(
      children: [
        Icon(
          micOn ? Icons.mic_rounded : Icons.mic_off_rounded,
          size: 16,
          color: PartyVoice.speaking.value.contains(id)
              ? Colors.greenAccent
              : Colors.white54,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            id == PartyVoice.me ? 'You' : id,
            style: AppText.caption.copyWith(color: Colors.white70),
          ),
        ),
        SizedBox(
          width: 120,
          child: Slider(
            value: PartyVoice.volumes[id] ?? 1,
            min: 0,
            max: 2,
            divisions: 20,
            onChanged: id == PartyVoice.me
                ? null
                : (v) => PartyVoice.setVolume(id, v),
          ),
        ),
      ],
    ),
  );

  Widget _tokenSourceForm({bool collapsed = false}) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          collapsed ? 'TOKEN SOURCE' : 'LIVEKIT TOKEN SOURCE',
          style: AppText.overline.copyWith(
            color: AppColors.textTertiary,
            letterSpacing: 1.2,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'This app has no account server, so the call token comes from you: '
          'a URL that answers {"url","token"} for {"room"}, or a token pasted '
          'here.',
          style: AppText.caption.copyWith(color: AppColors.textTertiary),
        ),
        const SizedBox(height: 8),
        _field(_endpoint, 'Token endpoint (optional)'),
        _field(_url, 'LiveKit URL (wss://…)'),
        _field(_token, 'Access token'),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton(
            onPressed: _save,
            child: const Text('Save'),
          ),
        ),
      ],
    ),
  );

  Widget _field(TextEditingController c, String hint) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: TextField(
      controller: c,
      style: AppText.caption.copyWith(color: Colors.white),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: AppText.caption.copyWith(color: Colors.white38),
        isDense: true,
        filled: true,
        fillColor: Colors.white10,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide.none,
        ),
      ),
    ),
  );
}
