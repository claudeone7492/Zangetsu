import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/di/injector.dart';
import '../../core/share/invite_clipboard.dart';
import '../../core/share/referral_link.dart';
import '../../core/subscription/subscription_repository.dart';
import '../../core/theme/app_text.dart';

/// "Invited by" — the field an invitee applies a friend's code in.
///
/// A shared link downloads the APK directly, so the code never reaches the app
/// on its own. The link is still on the clipboard at that point, so the field
/// starts from it and the code is applied on the way in: no tap, no prompt.
/// An empty field is simply an empty field, and a code typed into it is applied
/// when the keyboard is done.
class InviteCodeCard extends StatefulWidget {
  const InviteCodeCard({super.key, this.onApplied});

  /// Called once a code lands, so the host can refresh what the discount
  /// changes (the referral screen's summary, the paywall's quote).
  final VoidCallback? onApplied;

  @override
  State<InviteCodeCard> createState() => _InviteCodeCardState();
}

class _InviteCodeCardState extends State<InviteCodeCard> {
  final _codeCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _prefill();
  }

  @override
  void dispose() {
    _codeCtrl.dispose();
    super.dispose();
  }

  Future<void> _prefill() async {
    final code = await sl<InviteClipboard>().pendingCode();
    if (!mounted || code == null || _codeCtrl.text.isNotEmpty) return;
    _codeCtrl.text = ReferralLink.pretty(code);
    await _apply(report: false);
  }

  /// Applies whatever is in the field. A code recovered from the link applies
  /// silently — the person did not ask for it and does not need to be told.
  /// A code they typed reports why it did not take.
  Future<void> _apply({required bool report}) async {
    final raw = _codeCtrl.text.trim();
    if (raw.isEmpty) return;
    final result = await sl<SubscriptionApi>().applyReferralCode(raw);
    if (!mounted) return;
    if (result != null && result.ok) {
      widget.onApplied?.call();
      return;
    }
    if (!report) return;
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          content: Text(
            result == null
                ? 'Could not apply that code. Try again.'
                : result.message,
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Invited by', style: AppText.title),
          const SizedBox(height: 10),
          TextField(
            controller: _codeCtrl,
            textCapitalization: TextCapitalization.characters,
            textInputAction: TextInputAction.done,
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp('[A-Za-z0-9-]')),
            ],
            decoration: const InputDecoration(
              hintText: 'ZANG-XXXXXX',
              isDense: true,
            ),
            onSubmitted: (_) => _apply(report: true),
          ),
        ],
      ),
    );
  }
}
