import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/di/injector.dart';
import '../../core/share/invite_clipboard.dart';
import '../../core/share/referral_link.dart';
import '../../core/subscription/subscription_repository.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';

/// "Invited by" — the field an invitee applies a friend's code in.
///
/// A shared link downloads the APK directly, so the code never reaches the app
/// on its own. The link is still on the clipboard at that point, so the field
/// starts from it: install from a friend's link and the code is already there,
/// waiting on one tap. If the clipboard is empty, or the platform refuses the
/// read, the field is simply empty and the code can be typed.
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
  bool _busy = false;
  bool _prefilled = false;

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
    setState(() {
      _codeCtrl.text = ReferralLink.pretty(code);
      _prefilled = true;
    });
  }

  void _say(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _apply() async {
    final raw = _codeCtrl.text.trim();
    if (raw.isEmpty) return;
    setState(() => _busy = true);
    final result = await sl<SubscriptionApi>().applyReferralCode(raw);
    if (!mounted) return;
    setState(() => _busy = false);
    if (result == null) {
      _say('Could not apply that code. Try again.');
      return;
    }
    if (!result.ok) {
      _say(result.message);
      return;
    }
    _codeCtrl.clear();
    setState(() => _prefilled = false);
    _say('Invite applied. Your friend earns when you subscribe.');
    widget.onApplied?.call();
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
          const SizedBox(height: 4),
          Text(
            _prefilled
                ? 'Filled in from the link you installed from. Apply it before '
                      'you subscribe.'
                : 'Apply your friend\'s code before you subscribe. They earn '
                      '25% when you do.',
            style: AppText.caption.copyWith(color: AppColors.textTertiary),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _codeCtrl,
                  textCapitalization: TextCapitalization.characters,
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp('[A-Za-z0-9-]')),
                  ],
                  decoration: const InputDecoration(
                    hintText: 'ZANG-XXXXXX',
                    isDense: true,
                  ),
                  onSubmitted: (_) => _apply(),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(
                onPressed: _busy ? null : _apply,
                child: const Text('Apply'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
