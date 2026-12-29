import 'package:flutter/material.dart';

import '../../../l10n/l10n.dart';
import '../model/room_state.dart';
import '../voice/party_voice.dart';
import '../watch_together_controller.dart';

const _danger = Color(0xFFFF8A8C);

/// Someone in the room: their volume for you, and what you can do about them.
///
/// Ported from VyseTV's `member_menu.dart`. The three owner actions are the
/// room's, not yours — mute for everyone, letting them play and pause, and
/// handing over the room — and everything they change is carried on the roster
/// entry, so every client in the room sees it.
Future<void> showMemberMenu(
  BuildContext context,
  WatchTogetherController controller,
  RoomParticipant member,
) {
  final wide = MediaQuery.sizeOf(context).width >= 600;
  final body = _MemberMenu(controller: controller, member: member);
  if (!wide) {
    return showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xE6121212),
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => SingleChildScrollView(child: body),
    );
  }
  return showDialog<void>(
    context: context,
    builder: (_) => Dialog(
      backgroundColor: const Color(0xFF161616),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 380),
        child: SingleChildScrollView(child: body),
      ),
    ),
  );
}

class _MemberMenu extends StatefulWidget {
  const _MemberMenu({required this.controller, required this.member});

  final WatchTogetherController controller;
  final RoomParticipant member;

  @override
  State<_MemberMenu> createState() => _MemberMenuState();
}

class _MemberMenuState extends State<_MemberMenu> {
  late double _volume = PartyVoice.volumes[widget.member.userId] ?? 1.0;
  double _before = 1.0;

  bool get _muted => _volume == 0;

  void _set(double v) {
    setState(() => _volume = v);
    PartyVoice.setVolume(widget.member.userId, v);
  }

  void _toggleMute() {
    if (_volume == 0) {
      _set(_before == 0 ? 1 : _before);
    } else {
      _before = _volume;
      _set(0);
    }
  }

  void _then(VoidCallback action) {
    Navigator.of(context).pop();
    action();
  }

  Future<void> _kick() async {
    final name = widget.member.name.isEmpty
        ? context.l10n.guest
        : widget.member.name;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF161616),
        title: Text('${ctx.l10n.removeFromRoom} · $name'),
        content: Text(
          ctx.l10n.removeMemberBody,
          style: const TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(ctx.l10n.cancel),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFFF4D4F),
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(ctx.l10n.remove),
          ),
        ],
      ),
    );
    if (ok == true) await widget.controller.kick(widget.member.userId);
  }

  Future<void> _report() async {
    final name = widget.member.name.isEmpty
        ? context.l10n.guest
        : widget.member.name;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF161616),
        title: Text('${ctx.l10n.reportMember} · $name'),
        content: Text(
          ctx.l10n.reportMemberBody,
          style: const TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(ctx.l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(ctx.l10n.reportMember),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final messenger = ScaffoldMessenger.maybeOf(context);
    await widget.controller.report(widget.member.userId);
    messenger?.showSnackBar(
      SnackBar(content: Text(context.l10n.reportSent)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final m = widget.member;
    final controller = widget.controller;
    final me = controller.me;
    final isSelf = me?.userId == m.userId;
    final owner = controller.room?.hostId == m.userId;
    final inCall = PartyVoice.inCall.value.containsKey(m.userId);
    final status = [
      if (owner) l10n.hostBadge,
      inCall ? l10n.inTheCall : l10n.notInTheCall,
      if (m.silenced) l10n.mutedForEveryone,
    ].join(' · ');

    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 24,
                backgroundColor: Colors.white12,
                child: Text(
                  (m.name.isEmpty ? '?' : m.name[0]).toUpperCase(),
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      m.name.isEmpty ? l10n.guest : m.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      status,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: Colors.white60,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (!isSelf)
            Container(
              padding: const EdgeInsets.fromLTRB(4, 4, 12, 4),
              decoration: BoxDecoration(
                color: Colors.white10,
                borderRadius: BorderRadius.circular(18),
              ),
              child: Row(
                children: [
                  IconButton(
                    tooltip: _muted ? l10n.unmuteForYou : l10n.muteForYou,
                    onPressed: _toggleMute,
                    icon: Icon(
                      _muted
                          ? Icons.volume_off_rounded
                          : (_volume < .6
                                ? Icons.volume_down_rounded
                                : Icons.volume_up_rounded),
                      size: 21,
                      color: _muted ? _danger : Colors.white,
                    ),
                  ),
                  Expanded(
                    child: Slider(
                      value: _volume.clamp(0, 2),
                      max: 2,
                      divisions: 20,
                      onChanged: _set,
                    ),
                  ),
                  TextButton(
                    onPressed: () => _set(1),
                    child: Text(
                      '${(_volume * 100).round()}%',
                      style: const TextStyle(
                        color: Colors.white70,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          if (controller.isHost && !isSelf) ...[
            const SizedBox(height: 8),
            m.silenced
                ? _Action(
                    icon: Icons.mic_rounded,
                    label: l10n.letThemTalk,
                    onTap: () => _then(
                      () => controller.setSilenced(m.userId, false),
                    ),
                  )
                : _Action(
                    icon: Icons.mic_off_rounded,
                    label: l10n.muteForEveryone,
                    onTap: () => _then(
                      () => controller.setSilenced(m.userId, true),
                    ),
                  ),
            m.controls
                ? _Action(
                    icon: Icons.smart_display_outlined,
                    label: l10n.takeBackPlayPause,
                    onTap: () => _then(
                      () => controller.setControls(m.userId, false),
                    ),
                  )
                : _Action(
                    icon: Icons.smart_display_rounded,
                    label: l10n.letThemPlayPause,
                    onTap: () => _then(
                      () => controller.setControls(m.userId, true),
                    ),
                  ),
            _Action(
              icon: Icons.workspace_premium_rounded,
              label: l10n.makeHost,
              onTap: () => _then(() => controller.transferHost(m.userId)),
            ),
            const Divider(height: 17, color: Colors.white24),
            _Action(
              icon: Icons.person_remove_rounded,
              label: l10n.removeFromRoom,
              danger: true,
              onTap: _kick,
            ),
          ],
          if (!isSelf)
            _Action(
              icon: Icons.flag_outlined,
              label: l10n.reportMember,
              danger: true,
              onTap: _report,
            ),
        ],
      ),
    );
  }
}

class _Action extends StatelessWidget {
  const _Action({
    required this.icon,
    required this.label,
    required this.onTap,
    this.danger = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: SizedBox(
        height: 46,
        child: Row(
          children: [
            Icon(icon, size: 20, color: danger ? _danger : Colors.white54),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: danger ? _danger : Colors.white,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
