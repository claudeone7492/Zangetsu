import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../hive/safe_box.dart';
import '../ui/global_messenger.dart';
import 'referral_invite.dart';
import 'referral_link.dart';

/// Remembers the last invite code offered, so the same link is not dangled at
/// every launch.
abstract class PromptedCodeStore {
  Future<String?> read();
  Future<void> write(String code);
}

class HivePromptedCodeStore implements PromptedCodeStore {
  static const String _boxName = HivePendingReferralStore.boxName;
  static const String _key = 'promptedCode';

  Future<Box<dynamic>> _box() async => Hive.isBoxOpen(_boxName)
      ? Hive.box<dynamic>(_boxName)
      : await openBoxSafely<dynamic>(_boxName);

  @override
  Future<String?> read() async {
    final raw = (await _box()).get(_key);
    return raw is String ? raw : null;
  }

  @override
  Future<void> write(String code) async => (await _box()).put(_key, code);
}

/// Recovers an invite from the clipboard when the link only produced a file.
///
/// A shared link is now the download itself — one URL that unfurls as a card
/// and starts the APK on tap — so no page ever hands the code to the app. The
/// link is still on the clipboard moments after the download, which is the one
/// channel left: read it once, ask once, and the person who shared it keeps
/// the referral they earned instead of losing it to the install.
///
/// Offered at most once per code, and never while another invite is already
/// parked and waiting to be applied.
class InviteClipboard {
  InviteClipboard({
    required ReferralInvite invite,
    Future<String?> Function()? readClipboard,
    PromptedCodeStore? store,
    Future<bool> Function(String code)? confirm,
  }) : _invite = invite,
       _readClipboard = readClipboard ?? _systemClipboard,
       _store = store ?? HivePromptedCodeStore(),
       _confirm = confirm ?? _askToApply;

  final ReferralInvite _invite;
  final Future<String?> Function() _readClipboard;
  final PromptedCodeStore _store;
  final Future<bool> Function(String code) _confirm;

  /// Offers the invite sitting on the clipboard, if there is one worth
  /// offering. Silent otherwise — most launches have no invite on the board.
  Future<void> offer() async {
    try {
      if (await _invite.hasPending()) return;
      final code = extract(await _readClipboard());
      if (code == null) return;
      if (await _store.read() == code) return;
      await _store.write(code);
      if (await _confirm(code)) await _invite.apply(code);
    } catch (_) {
      // A clipboard the platform refuses to read, or a store that will not
      // open, costs an invite — not the launch.
    }
  }

  /// The invite code in [text], whether it is the whole message, a link
  /// inside one, or a bare code someone retyped.
  static String? extract(String? text) {
    if (text == null || text.isEmpty) return null;
    for (final match in _url.allMatches(text)) {
      final raw = match.group(0)!.replaceAll(_trailing, '');
      final uri = Uri.tryParse(raw);
      if (uri == null) continue;
      final code = ReferralLink.parse(uri);
      if (code != null) return code;
    }
    // Links are already settled above: a code inside a link that is not an
    // invite must not be picked up by the bare-code pass.
    final bare = _bare.firstMatch(text.replaceAll(_url, ' '));
    return bare == null ? null : ReferralLink.normalize(bare.group(0));
  }

  static final RegExp _url = RegExp(
    r'(?:https?://|zangetsu://)\S+',
    caseSensitive: false,
  );

  /// Punctuation that ends a sentence rather than a URL.
  static final RegExp _trailing = RegExp(r'''[).,;:!?"']+$''');

  /// Deliberately narrow: a bare code is only read when it carries the prefix,
  /// so ordinary clipboard text is never mistaken for an invite.
  static final RegExp _bare = RegExp(
    r'\bZANG-?[A-Z0-9]{4,20}\b',
    caseSensitive: false,
  );

  static Future<String?> _systemClipboard() async {
    try {
      return (await Clipboard.getData(Clipboard.kTextPlain))?.text;
    } catch (_) {
      // Android only allows the read while the app has focus, and some OEMs
      // refuse it outright.
      return null;
    }
  }

  static Future<bool> _askToApply(String code) async {
    final context = rootNavigatorKey.currentContext;
    if (context == null) return false;
    final answer = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('You were invited'),
        content: Text(
          'Apply invite ${ReferralLink.pretty(code)} to this account?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Not now'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Apply'),
          ),
        ],
      ),
    );
    return answer ?? false;
  }
}
