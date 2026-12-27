import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/di/injector.dart';
import '../../core/party/chat_quote.dart';
import '../../core/party/party_alerts.dart';
import '../../core/party/party_dm.dart';
import '../../core/party/party_social.dart';
import '../../core/supabase/supabase_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../l10n/l10n.dart';

/// One conversation with one friend.
///
/// Messages ride a Supabase broadcast channel both sides derive from their two
/// ids, and each side writes what it saw to disk — which is what makes the
/// thread survive the app closing even though broadcast keeps no history.
/// Everything older than a day is dropped on load, as upstream's DMs were.
class PartyDmScreen extends StatefulWidget {
  const PartyDmScreen({
    super.key,
    required this.peer,
    this.transport,
    this.thread,
  });

  final PartyProfile peer;

  /// Injected by tests.
  final PartyDm? transport;
  final DmThread? thread;

  static Route<void> route(PartyProfile peer) =>
      MaterialPageRoute(builder: (_) => PartyDmScreen(peer: peer));

  @override
  State<PartyDmScreen> createState() => _PartyDmScreenState();
}

class _PartyDmScreenState extends State<PartyDmScreen>
    with WidgetsBindingObserver {
  late final DmThread _thread =
      widget.thread ?? DmThread.forPair(_meId ?? '', widget.peer.id);
  PartyDm? _dm;
  final _input = TextEditingController();

  /// The message being answered, shown above the composer until sent or
  /// dismissed. Held in state, not in the controller, so clearing the text
  /// does not lose the quote.
  ChatQuote? _reply;

  /// Whether the app is in front. A message that arrives while it is not gets
  /// a tone; one that lands in a chat you are looking at does not.
  bool _foreground = true;
  StreamSubscription<DmMessage>? _sub;
  bool get _live => _dm != null;

  String? get _meId => PartySocial.me.value?.id;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    PartyAlerts.openChats++;
    unawaited(_open());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
  }

  Future<void> _open() async {
    await PartySocial.load();
    await _thread.load();
    if (!mounted) return;
    setState(() {});
    final transport = widget.transport;
    if (transport != null) {
      _dm = transport;
    } else if (sl.isRegistered<SupabaseService>() &&
        widget.peer.id.isNotEmpty &&
        !widget.peer.id.startsWith('code:')) {
      _dm = PartyDm(sl<SupabaseService>(), thread: _thread);
      await _dm!.open(widget.peer.id);
    }
    _sub = _dm?.incoming.listen((message) {
      if (!_foreground) {
        unawaited(
          PartyAlerts.announce(PartySound.message, fromId: message.from),
        );
      }
      if (_thread.add(message)) {
        unawaited(_thread.save());
        if (mounted) setState(() {});
      }
    });
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    if (PartyAlerts.openChats > 0) PartyAlerts.openChats--;
    _sub?.cancel();
    _input.dispose();
    unawaited(_dm?.close());
    super.dispose();
  }

  Future<void> _send() async {
    final dm = _dm;
    final text = _input.text;
    if (dm == null || text.trim().isEmpty) return;
    _input.clear();
    final quote = _reply;
    _reply = null;
    final ok = await dm.send(widget.peer.id, text, quote: quote);
    if (!mounted) return;
    if (ok) {
      setState(() {});
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(context.l10n.partyDmOffline),
          backgroundColor: AppColors.danger,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Scaffold(
      backgroundColor: AppColors.defaultBg,
      appBar: AppBar(
        backgroundColor: AppColors.defaultBg,
        title: Text(widget.peer.name, style: AppText.title),
        actions: [
          PopupMenuButton<String>(
            key: const ValueKey('dm-menu'),
            color: AppColors.surface,
            onSelected: (value) async {
              switch (value) {
                case 'mute':
                  await PartyMutes.toggle(widget.peer.id);
                case 'dnd':
                  await PartyAlerts.setDnd(!PartyAlerts.dnd.value);
              }
              if (mounted) setState(() {});
            },
            itemBuilder: (context) => [
              PopupMenuItem(
                value: 'mute',
                child: Text(
                  PartyMutes.has(widget.peer.id)
                      ? 'Unmute notifications'
                      : 'Mute notifications',
                ),
              ),
              PopupMenuItem(
                value: 'dnd',
                child: Text(
                  PartyAlerts.dnd.value
                      ? 'Turn off Do not disturb'
                      : 'Do not disturb',
                ),
              ),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          if (!_live)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: Text(l10n.partyDmOffline, style: AppText.caption),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(l10n.partyDmExpiry, style: AppText.caption),
            ),
          ),
          Expanded(
            child: _thread.messages.isEmpty
                ? Center(child: Text(l10n.chat, style: AppText.caption))
                : ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: _thread.messages.length,
                    itemBuilder: (context, i) {
                      final m = _thread.messages[i];
                      final quote = m.replyTo;
                      return Align(
                        alignment: m.mine
                            ? Alignment.centerRight
                            : Alignment.centerLeft,
                        child: GestureDetector(
                          key: ValueKey('dm-bubble-${m.id}'),
                          onLongPress: () => setState(() {
                            _reply = ChatQuote.fromMessage(
                              id: m.id,
                              user: m.from,
                              body: m.body,
                            );
                          }),
                          child: Container(
                            margin: const EdgeInsets.only(bottom: 8),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 10,
                            ),
                            constraints: const BoxConstraints(maxWidth: 320),
                            decoration: BoxDecoration(
                              color: m.mine
                                  ? AppColors.accent
                                  : AppColors.surface2,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if (quote != null)
                                  _QuotedMessage(
                                    quote: quote,
                                    mine: quote.isMine(_meId),
                                    onAccent: m.mine,
                                  ),
                                Text(m.body, style: AppText.body),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
          ),
          if (_reply case final reply?)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
              child: Row(
                children: [
                  Expanded(child: _QuotedMessage(quote: reply, mine: false)),
                  IconButton(
                    icon: const Icon(Icons.close, size: 18),
                    tooltip: 'Cancel reply',
                    onPressed: () => setState(() => _reply = null),
                  ),
                ],
              ),
            ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _input,
                      onSubmitted: (_) => _send(),
                      decoration: InputDecoration(
                        hintText: l10n.message,
                        border: const OutlineInputBorder(),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    onPressed: _live ? _send : null,
                    icon: const Icon(Icons.send_rounded),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The block a reply shows of what it answers: a bar, the quoted text in
/// one line, and a tint when the quote is the reader's own message.
class _QuotedMessage extends StatelessWidget {
  const _QuotedMessage({
    required this.quote,
    required this.mine,
    this.onAccent = false,
  });

  final ChatQuote quote;
  final bool mine;

  /// Set inside the reader's own bubbles, where the surface colour would be
  /// unreadable against the accent fill.
  final bool onAccent;

  @override
  Widget build(BuildContext context) {
    final bar = mine
        ? AppColors.accent
        : onAccent
        ? Colors.white70
        : AppColors.textTertiary;
    final text = onAccent ? Colors.white70 : AppColors.textSecondary;
    return Container(
      key: const ValueKey('dm-quote'),
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.only(left: 8),
      decoration: BoxDecoration(
        border: Border(left: BorderSide(color: bar, width: 3)),
      ),
      child: Text(
        quote.body,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: AppText.caption.copyWith(
          color: text,
          fontWeight: mine ? FontWeight.w700 : FontWeight.w400,
        ),
      ),
    );
  }
}
