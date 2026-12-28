import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/di/injector.dart';
import '../../../core/party/party_library.dart';
import '../../../core/party/party_lobby.dart';
import '../../../core/party/party_social.dart';
import '../../../core/supabase/supabase_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text.dart';

/// Opens a friend's list.
///
/// The list is asked for, not fetched: [PartyLibrary] sends the question over
/// the lobby and the friend's device answers on the pair channel. Whatever they
/// last sent is shown immediately and labelled with when it was true, because a
/// friend who is not in Party cannot answer.
Future<void> showFriendLibrarySheet(
  BuildContext context, {
  required PartyProfile friend,
  required PartyLobbyChannel? lobby,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _FriendLibrarySheet(friend: friend, lobby: lobby),
  );
}

class _FriendLibrarySheet extends StatefulWidget {
  const _FriendLibrarySheet({required this.friend, required this.lobby});

  final PartyProfile friend;
  final PartyLobbyChannel? lobby;

  @override
  State<_FriendLibrarySheet> createState() => _FriendLibrarySheetState();
}

class _FriendLibrarySheetState extends State<_FriendLibrarySheet> {
  ProfileLibrary? _library;
  bool _asking = false;

  bool get _available => sl.isRegistered<SupabaseService>();

  @override
  void initState() {
    super.initState();
    _library = PartyLibrary.cachedFor(widget.friend.id);
    unawaited(_ask());
  }

  Future<void> _ask() async {
    if (!_available) return;
    final lobby = widget.lobby;
    final sb = sl<SupabaseService>();
    await PartyLibrary.listen(sb, widget.friend.id);
    if (!mounted) return;
    setState(() => _asking = true);
    await lobby?.askLibrary(widget.friend.id);
    if (!mounted) return;
    // The answer arrives asynchronously; the spinner is a hint, not a gate.
    setState(() => _asking = false);
  }

  @override
  void dispose() {
    if (_available) {
      unawaited(PartyLibrary.stop(sl<SupabaseService>(), widget.friend.id));
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<Map<String, ProfileLibrary>>(
      valueListenable: PartyLibrary.received,
      builder: (context, received, _) {
        final library = received[widget.friend.id] ?? _library;
        final titles = library?.titles ?? const <LibraryTitle>[];
        return Container(
          decoration: const BoxDecoration(
            color: Color(0xFF121212),
            borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
          ),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 16,
                        backgroundColor: AppColors.surface2,
                        child: Text(
                          widget.friend.name.isEmpty
                              ? '#'
                              : widget.friend.name[0].toUpperCase(),
                          style: AppText.body.copyWith(color: Colors.white),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              widget.friend.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppText.title.copyWith(
                                color: Colors.white,
                              ),
                            ),
                            Text(
                              library == null
                                  ? 'Their list'
                                  : '${titles.length} titles · '
                                        '${_when(library.at)}',
                              style: AppText.caption.copyWith(
                                color: AppColors.textTertiary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Ask again',
                        onPressed: _asking ? null : _ask,
                        icon: _asking
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(
                                Icons.refresh_rounded,
                                color: Colors.white70,
                                size: 20,
                              ),
                      ),
                    ],
                  ),
                ),
                ValueListenableBuilder<bool>(
                  valueListenable: PartyLibrary.sharing,
                  builder: (context, sharing, _) => SwitchListTile(
                    dense: true,
                    value: sharing,
                    onChanged: (v) => unawaited(PartyLibrary.setSharing(v)),
                    title: Text(
                      'Share my list with friends',
                      style: AppText.body.copyWith(color: Colors.white),
                    ),
                    subtitle: Text(
                      sharing
                          ? 'A friend sees your My List when they ask'
                          : 'You still ask; you just do not answer',
                      style: AppText.caption.copyWith(
                        color: AppColors.textTertiary,
                      ),
                    ),
                  ),
                ),
                if (titles.isEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
                    child: Text(
                      _available
                          ? 'Nothing yet. A friend answers while Party is '
                                'open, so their list may arrive later.'
                          : 'A friend’s list needs the Party connection.',
                      style: AppText.body.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  )
                else
                  Flexible(
                    child: ListView.builder(
                      shrinkWrap: true,
                      padding: const EdgeInsets.fromLTRB(12, 8, 12, 16),
                      itemCount: titles.length,
                      itemBuilder: (context, i) => _titleRow(titles[i]),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _titleRow(LibraryTitle title) {
    return ListTile(
      dense: true,
      leading: title.cover.isEmpty
          ? const Icon(Icons.movie_outlined, color: Colors.white38, size: 20)
          : ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: Image.network(
                title.cover,
                width: 28,
                height: 40,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => const Icon(
                  Icons.movie_outlined,
                  color: Colors.white38,
                  size: 20,
                ),
              ),
            ),
      title: Text(
        title.title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: AppText.body.copyWith(color: Colors.white),
      ),
      subtitle: Text(
        [title.kind, if (title.year != null) '${title.year}'].join(' · '),
        style: AppText.caption.copyWith(color: AppColors.textTertiary),
      ),
    );
  }

  /// "just now" / "2h ago" / "on 4/3" — the list is a snapshot, so it says when
  /// the snapshot was taken rather than pretending to be live.
  static String _when(DateTime at) {
    final diff = DateTime.now().difference(at);
    if (diff.inMinutes < 1) return 'just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    return 'on ${at.day}/${at.month}';
  }
}
