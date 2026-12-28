import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/di/injector.dart';
import '../../../core/party/party_feed.dart';
import '../../../core/supabase/supabase_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text.dart';
import '../watch_together_controller.dart';

/// Opens the lounge's feed: what the people in this room had to say about what
/// they are watching.
///
/// Party here is realtime only, so the feed is a broadcast — nothing is stored
/// on a server. [PartyFeed] writes every post it hears to a local log, so the
/// feed survives the app being closed and still reads while the room is quiet.
Future<void> showPartyFeedSheet(
  BuildContext context,
  WatchTogetherController controller,
) {
  final room = controller.room;
  if (room == null) return Future.value();
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _PartyFeedSheet(
      code: room.code,
      showTitle: room.showTitle,
      cover: room.cover,
    ),
  );
}

class _PartyFeedSheet extends StatefulWidget {
  const _PartyFeedSheet({
    required this.code,
    required this.showTitle,
    required this.cover,
  });

  final String code;
  final String showTitle;
  final String cover;

  @override
  State<_PartyFeedSheet> createState() => _PartyFeedSheetState();
}

class _PartyFeedSheetState extends State<_PartyFeedSheet> {
  PartyFeed? _feed;
  final _composer = TextEditingController();
  final _scroll = ScrollController();
  bool _attachTitle = true;
  bool _sending = false;

  /// A feed needs Party's transport. Without Supabase the room itself could not
  /// exist, so this only shows on a build that never joined one.
  bool get _available => sl.isRegistered<SupabaseService>();

  @override
  void initState() {
    super.initState();
    unawaited(_open());
  }

  Future<void> _open() async {
    if (!_available) return;
    final feed = PartyFeed(sl<SupabaseService>(), widget.code);
    _feed = feed;
    await feed.open();
    if (!mounted) return;
    setState(() {});
    // Whichever is newer (the log, or posts that arrived before the first
    // build) is the list to watch.
    feed.posts.addListener(_onPosts);
    _onPosts();
  }

  void _onPosts() {
    if (!mounted) return;
    setState(() {});
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) return;
      _scroll.jumpTo(0);
    });
  }

  @override
  void dispose() {
    _feed?.posts.removeListener(_onPosts);
    unawaited(_feed?.close());
    _composer.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final feed = _feed;
    final body = _composer.text.trim();
    if (feed == null || body.isEmpty || _sending) return;
    setState(() => _sending = true);
    final attached = _attachTitle && widget.showTitle.trim().isNotEmpty;
    final ok = await feed.post(
      body,
      title: attached ? widget.showTitle : null,
      cover: attached ? widget.cover : null,
    );
    if (!mounted) return;
    setState(() => _sending = false);
    if (ok) {
      _composer.clear();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('The post did not go out. Try again.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final posts = _feed?.posts.value ?? const <FeedPost>[];
    return Container(
      decoration: const BoxDecoration(
        color: Color(0xFF121212),
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(context).viewInsets.bottom,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 2),
                child: Row(
                  children: [
                    const Icon(
                      Icons.forum_outlined,
                      size: 18,
                      color: Colors.white70,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Lounge feed',
                      style: AppText.title.copyWith(color: Colors.white),
                    ),
                    const Spacer(),
                    Text(
                      widget.code,
                      style: AppText.caption.copyWith(
                        color: AppColors.textTertiary,
                        letterSpacing: 1.2,
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                child: Text(
                  'Everyone in this lounge sees it. Kept on your device for '
                  'two days.',
                  style: AppText.caption.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
              if (!_available)
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                  child: Text(
                    'The feed needs the Party connection, which is not '
                    'available on this build.',
                    style: AppText.body.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                )
              else ...[
                if (posts.isEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
                    child: Text(
                      'Nothing yet. Start the conversation.',
                      style: AppText.body.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  )
                else
                  Flexible(
                    child: ListView.builder(
                      controller: _scroll,
                      shrinkWrap: true,
                      padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
                      itemCount: posts.length,
                      itemBuilder: (context, i) => _post(posts[i]),
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (widget.showTitle.trim().isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(left: 4, bottom: 6),
                          child: FilterChip(
                            selected: _attachTitle,
                            onSelected: (v) =>
                                setState(() => _attachTitle = v),
                            label: Text(
                              'About ${widget.showTitle}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppText.caption.copyWith(
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _composer,
                              style: const TextStyle(color: Colors.white),
                              minLines: 1,
                              maxLines: 4,
                              textInputAction: TextInputAction.send,
                              onSubmitted: (_) => _send(),
                              decoration: const InputDecoration(
                                hintText: 'Say something about the watch…',
                                hintStyle: TextStyle(color: Colors.white38),
                                border: OutlineInputBorder(),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          IconButton.filled(
                            onPressed: _sending ? null : _send,
                            icon: const Icon(Icons.send_rounded, size: 20),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _post(FeedPost post) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: 14,
            backgroundColor: AppColors.surface2,
            child: Text(
              post.fromName.isEmpty ? '#' : post.fromName[0].toUpperCase(),
              style: AppText.caption.copyWith(color: Colors.white),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        post.fromName.isEmpty ? 'Someone' : post.fromName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.caption.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      _when(post.at),
                      style: AppText.caption.copyWith(
                        color: AppColors.textTertiary,
                        fontSize: 10,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  post.body,
                  style: AppText.body.copyWith(color: Colors.white),
                ),
                if (post.title != null && post.title!.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      const Icon(
                        Icons.play_circle_outline_rounded,
                        size: 12,
                        color: Colors.white38,
                      ),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          post.title!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppText.caption.copyWith(
                            color: AppColors.textTertiary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Relative for the last day, then the date: a feed spanning two days has to
  /// say which day without making yesterday's posts look fresh.
  static String _when(DateTime at) {
    final diff = DateTime.now().difference(at);
    if (diff.inMinutes < 1) return 'now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m';
    if (diff.inHours < 24) return '${diff.inHours}h';
    return '${at.day}/${at.month}';
  }
}
