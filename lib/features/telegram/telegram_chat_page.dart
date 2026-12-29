import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/telegram/telegram_service.dart';
import '../../core/telegram/telegram_video_feed.dart';
import '../../l10n/l10n.dart';
import 'telegram_widgets.dart';

/// One channel's videos, scrolled endlessly, searched in place.
///
/// Ported from VyseTV's `TelegramChatPage`. What it adds over the channel list
/// is the two things the feature was missing: the grid keeps asking for older
/// posts as it is scrolled (each page continues from the oldest post id on
/// screen), and the search box narrows the chat itself — TDLib's own in-chat
/// search on a signed-in build, a filter over the readable posts on the preview.
class TelegramChatPage extends StatefulWidget {
  const TelegramChatPage({
    super.key,
    required this.channel,
    required this.service,
  });

  /// The channel, as the list saved it (`@name`).
  final String channel;
  final TelegramService service;

  @override
  State<TelegramChatPage> createState() => _TelegramChatPageState();
}

class _TelegramChatPageState extends State<TelegramChatPage> {
  final TgVideoFeed _feed = TgVideoFeed();
  final ScrollController _scroll = ScrollController();
  final TextEditingController _search = TextEditingController();
  Timer? _debounce;
  bool _searching = false;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
    _open('');
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _scroll.dispose();
    _search.dispose();
    _feed.dispose();
    super.dispose();
  }

  void _open(String query) {
    _feed.start(widget.service.videos(widget.channel, query: query));
  }

  void _onScroll() {
    if (!_scroll.hasClients) return;
    if (_scroll.position.extentAfter < 700) unawaited(_feed.more());
  }

  void _onQueryChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () {
      if (!mounted) return;
      _open(value.trim());
    });
  }

  void _toggleSearch() {
    setState(() => _searching = !_searching);
    if (!_searching) {
      _search.clear();
      _open('');
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.channel),
        actions: [
          IconButton(
            tooltip: l10n.search,
            icon: Icon(_searching ? Icons.search_off_rounded : Icons.search),
            onPressed: _toggleSearch,
          ),
        ],
      ),
      body: Column(
        children: [
          if (_searching)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
              child: TextField(
                controller: _search,
                autofocus: true,
                textInputAction: TextInputAction.search,
                onChanged: _onQueryChanged,
                onSubmitted: (value) {
                  _debounce?.cancel();
                  _open(value.trim());
                },
                decoration: InputDecoration(
                  hintText: l10n.search,
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: IconButton(
                    tooltip: l10n.cancel,
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () {
                      _search.clear();
                      _open('');
                    },
                  ),
                  isDense: true,
                  border: const OutlineInputBorder(),
                ),
              ),
            ),
          Expanded(
            child: ListenableBuilder(
              listenable: _feed,
              builder: (context, _) {
                final query = _search.text.trim();
                return Scrollbar(
                  controller: _scroll,
                  child: CustomScrollView(
                    controller: _scroll,
                    slivers: [
                      const SliverToBoxAdapter(child: SizedBox(height: 8)),
                      ...tgVideoGrid(
                        context,
                        _feed,
                        empty: query.isEmpty
                            ? l10n.telegramNoStreams
                            : l10n.telegramSearchEmpty,
                        emptyBody: query.isEmpty
                            ? l10n.telegramPrivateHint
                            : l10n.telegramSearchEmptyBody,
                      ),
                      const SliverToBoxAdapter(child: SizedBox(height: 24)),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
