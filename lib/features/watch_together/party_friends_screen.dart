import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/di/injector.dart';
import '../../core/party/party_lobby.dart';
import '../../core/party/party_social.dart';
import '../../core/supabase/supabase_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../core/ui/app_dialog.dart';
import '../../l10n/l10n.dart';
import '../../core/party/party_library.dart';
import 'party_dm_screen.dart';
import 'ui/friend_library_sheet.dart';
import 'ui/watch_party_lobby_screen.dart';

/// Party's people: your code, the friends you added, and who is online.
///
/// Online means "in the lobby right now" — the same Supabase presence the watch
/// rooms use, on one shared channel. Nothing about a friend is stored on a
/// server; the code you swap is the whole handshake.
class PartyFriendsScreen extends StatefulWidget {
  const PartyFriendsScreen({super.key, this.lobby});

  /// Injected by tests; the app joins the real lobby.
  final PartyLobbyChannel? lobby;

  static Route<void> route() =>
      MaterialPageRoute(builder: (_) => const PartyFriendsScreen());

  @override
  State<PartyFriendsScreen> createState() => _PartyFriendsScreenState();
}

class _PartyFriendsScreenState extends State<PartyFriendsScreen> {
  PartyLobbyChannel? _lobby;
  final _code = TextEditingController();
  String? _problem;

  @override
  void initState() {
    super.initState();
    unawaited(_open());
  }

  Future<void> _open() async {
    await PartySocial.load();
    await PartyLibrary.load();
    if (!mounted) return;
    setState(() {});
    if (widget.lobby != null) {
      _lobby = widget.lobby;
      await _lobby!.join();
      return;
    }
    if (sl.isRegistered<SupabaseService>()) {
      final lobby = PartyLobby(sl<SupabaseService>());
      _lobby = lobby;
      await lobby.join();
    }
  }

  @override
  void dispose() {
    _code.dispose();
    unawaited(_lobby?.leave());
    super.dispose();
  }

  Future<void> _add() async {
    final ok = await PartySocial.addFriend(_code.text);
    if (!mounted) return;
    setState(() {
      _problem = ok ? null : context.l10n.partyBadCode;
      if (ok) _code.clear();
    });
  }

  Future<void> _rename() async {
    final controller = TextEditingController(text: PartySocial.me.value?.name);
    final name = await AppDialog.show<String>(
      context,
      title: context.l10n.yourName,
      body: TextField(
        controller: controller,
        autofocus: true,
        textInputAction: TextInputAction.done,
        onSubmitted: (v) => Navigator.of(context, rootNavigator: true).pop(v),
      ),
      actions: [
        TvAlertAction(
          label: context.l10n.cancel,
          onTap: () => Navigator.of(context, rootNavigator: true).pop(),
        ),
        TvAlertAction(
          label: context.l10n.save,
          primary: true,
          onTap: () =>
              Navigator.of(context, rootNavigator: true).pop(controller.text),
        ),
      ],
    );
    controller.dispose();
    if (name == null) return;
    await PartySocial.rename(name);
    await _lobby?.republish();
    if (mounted) setState(() {});
  }

  Future<void> _saveLounge() async {
    final controller = TextEditingController();
    final code = await AppDialog.show<String>(
      context,
      title: context.l10n.partyLoungeAdd,
      body: TextField(
        controller: controller,
        autofocus: true,
        textCapitalization: TextCapitalization.characters,
        decoration: InputDecoration(labelText: context.l10n.enterRoomCode),
      ),
      actions: [
        TvAlertAction(
          label: context.l10n.cancel,
          onTap: () => Navigator.of(context, rootNavigator: true).pop(),
        ),
        TvAlertAction(
          label: context.l10n.save,
          primary: true,
          onTap: () =>
              Navigator.of(context, rootNavigator: true).pop(controller.text),
        ),
      ],
    );
    controller.dispose();
    if (code == null) return;
    await PartySocial.addLounge('', code);
    if (mounted) setState(() {});
  }

  Future<void> _copyCode() async {
    final code = PartySocial.me.value?.code;
    if (code == null) return;
    await Clipboard.setData(ClipboardData(text: code));
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(context.l10n.copy)));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Scaffold(
      backgroundColor: AppColors.defaultBg,
      appBar: AppBar(
        backgroundColor: AppColors.defaultBg,
        title: Text(l10n.partyFriends, style: AppText.title),
        actions: [
          IconButton(
            tooltip: l10n.yourName,
            icon: const Icon(Icons.badge_outlined),
            onPressed: _rename,
          ),
        ],
      ),
      body: ValueListenableBuilder<PartyProfile?>(
        valueListenable: PartySocial.me,
        builder: (context, me, _) {
          if (me == null) {
            return const Center(child: CircularProgressIndicator());
          }
          return ValueListenableBuilder<List<PartyProfile>>(
            valueListenable: PartySocial.friends,
            builder: (context, friends, _) {
              return ValueListenableBuilder<Map<String, PartyProfile>>(
                valueListenable: PartyLobby.online,
                builder: (context, online, _) {
                  final onlineCodes = {for (final p in online.values) p.code};
                  return ListView(
                    padding: const EdgeInsets.only(bottom: 24),
                    children: [
                      _CodeCard(
                        name: me.name,
                        code: me.code,
                        onCopy: _copyCode,
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                        child: Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _code,
                                textCapitalization:
                                    TextCapitalization.characters,
                                onSubmitted: (_) => _add(),
                                decoration: InputDecoration(
                                  labelText: l10n.partyAddFriend,
                                  border: const OutlineInputBorder(),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            FilledButton(
                              onPressed: _add,
                              child: Text(l10n.add),
                            ),
                          ],
                        ),
                      ),
                      if (_problem case final p?)
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          child: Text(
                            p,
                            style: AppText.caption.copyWith(
                              color: AppColors.danger,
                            ),
                          ),
                        ),
                      if (friends.isEmpty)
                        Padding(
                          padding: const EdgeInsets.all(24),
                          child: Text(
                            l10n.partyFriendsEmpty,
                            style: AppText.caption,
                            textAlign: TextAlign.center,
                          ),
                        )
                      else
                        for (final friend in friends)
                          ListTile(
                            onTap: () => Navigator.of(
                              context,
                            ).push(PartyDmScreen.route(friend)),
                            leading: CircleAvatar(
                              backgroundColor: AppColors.surface2,
                              child: Text(
                                friend.name.isEmpty
                                    ? '#'
                                    : friend.name[0].toUpperCase(),
                                style: AppText.body,
                              ),
                            ),
                            title: Text(friend.name, style: AppText.body),
                            subtitle: Text(
                              onlineCodes.contains(friend.code)
                                  ? l10n.partyOnline
                                  : friend.code,
                              style: AppText.caption,
                            ),
                            trailing: PopupMenuButton<String>(
                              onSelected: (value) async {
                                if (value == 'block') {
                                  await PartySocial.block(friend.code);
                                } else if (value == 'library') {
                                  await showFriendLibrarySheet(
                                    context,
                                    friend: friend,
                                    lobby: _lobby,
                                  );
                                  return;
                                } else {
                                  await PartySocial.removeFriend(friend.code);
                                }
                                if (context.mounted) setState(() {});
                              },
                              itemBuilder: (_) => [
                                PopupMenuItem(
                                  value: 'library',
                                  child: const Text('Their list'),
                                ),
                                PopupMenuItem(
                                  value: 'remove',
                                  child: Text(l10n.remove),
                                ),
                                PopupMenuItem(
                                  value: 'block',
                                  child: Text(l10n.blocked),
                                ),
                              ],
                            ),
                          ),
                      ValueListenableBuilder<List<PartyLounge>>(
                        valueListenable: PartySocial.lounges,
                        builder: (context, lounges, _) => Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Padding(
                              padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
                              child: Text(
                                l10n.partyLounges,
                                style: AppText.title,
                              ),
                            ),
                            if (lounges.isEmpty)
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                ),
                                child: Text(
                                  l10n.partyLoungeEmpty,
                                  style: AppText.caption,
                                ),
                              )
                            else
                              for (final lounge in lounges)
                                ListTile(
                                  leading: const Icon(
                                    Icons.meeting_room_outlined,
                                  ),
                                  title: Text(lounge.name, style: AppText.body),
                                  subtitle: Text(
                                    lounge.code,
                                    style: AppText.caption,
                                  ),
                                  onTap: () => Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (_) => WatchPartyLobbyScreen(
                                        initialCode: lounge.code,
                                      ),
                                    ),
                                  ),
                                  trailing: IconButton(
                                    icon: const Icon(Icons.delete_outline),
                                    onPressed: () async {
                                      await PartySocial.removeLounge(
                                        lounge.code,
                                      );
                                      if (context.mounted) setState(() {});
                                    },
                                  ),
                                ),
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                              ),
                              child: TextButton.icon(
                                onPressed: _saveLounge,
                                icon: const Icon(Icons.add_rounded),
                                label: Text(l10n.partyLoungeAdd),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  );
                },
              );
            },
          );
        },
      ),
    );
  }
}

class _CodeCard extends StatelessWidget {
  const _CodeCard({
    required this.name,
    required this.code,
    required this.onCopy,
  });

  final String name;
  final String code;
  final VoidCallback onCopy;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(context.l10n.partyFriendCode, style: AppText.caption),
                const SizedBox(height: 4),
                Text(
                  code,
                  style: AppText.title.copyWith(fontSize: 26, letterSpacing: 6),
                ),
                const SizedBox(height: 4),
                Text(name, style: AppText.caption),
              ],
            ),
          ),
          IconButton(
            tooltip: context.l10n.copy,
            icon: const Icon(Icons.copy_rounded),
            onPressed: onCopy,
          ),
        ],
      ),
    );
  }
}
