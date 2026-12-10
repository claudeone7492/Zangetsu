import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/di/injector.dart';
import '../../core/share/referral_link.dart';
import '../../core/subscription/subscription_models.dart';
import '../../core/subscription/subscription_repository.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';

/// Refer & earn: the device's share code, the people it referred, the credit
/// they have earned, and the cash-out flow.
class ReferralScreen extends StatefulWidget {
  const ReferralScreen({super.key});

  @override
  State<ReferralScreen> createState() => _ReferralScreenState();
}

class _ReferralScreenState extends State<ReferralScreen> {
  SubscriptionApi get _api => sl<SubscriptionApi>();

  final _codeCtrl = TextEditingController();
  bool _loading = true;
  bool _busy = false;
  ReferralSummary? _summary;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _codeCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final summary = await _api.referralSummary();
    if (!mounted) return;
    setState(() {
      _loading = false;
      _summary = summary;
      if (summary == null) {
        _error = 'Could not load your referral account. Check your connection.';
      }
    });
  }

  Future<void> _copy(String code) async {
    await Clipboard.setData(ClipboardData(text: code));
    if (!mounted) return;
    _say('Referral code copied.');
  }

  Future<void> _share(String code) async {
    await SharePlus.instance.share(
      ShareParams(
        subject: 'Join me on Zangetsu',
        text:
            'Join me on Zangetsu. Install it from this link and the invite '
            'applies on its own: ${ReferralLink.joinUrl(code)}\n\n'
            'If it does not apply, enter ${ReferralLink.pretty(code)} in '
            'Settings › Refer & earn.',
      ),
    );
  }

  Future<void> _applyCode() async {
    final code = _codeCtrl.text.trim();
    if (code.isEmpty) return;
    setState(() => _busy = true);
    final result = await _api.applyReferralCode(code);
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
    _say('Referral code applied. Your friend earns when you subscribe.');
    await _load();
  }

  Future<void> _withdraw(ReferralSummary summary) async {
    final result = await showModalBottomSheet<WithdrawalResult>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => _WithdrawalSheet(availableCents: summary.availableCents),
    );
    if (!mounted || result == null) return;
    if (result.ok) {
      _say(
        'Withdrawal requested. We will pay it into your bank account after '
        'review.',
      );
      await _load();
    } else {
      _say(result.message);
    }
  }

  void _say(String message) {
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: AppColors.surface2,
          content: Text(message),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Refer & earn')),
      body: _loading
          ? const Center(child: CircularProgressIndicator(strokeWidth: 2.4))
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
                children: [
                  if (_error != null) _notice(_error!),
                  if (_summary != null) ..._body(_summary!),
                  const SizedBox(height: 24),
                  _applyCard(),
                ],
              ),
            ),
    );
  }

  List<Widget> _body(ReferralSummary summary) {
    final nextReward = (summary.availablePercent % 25);
    return [
      _codeCard(summary),
      const SizedBox(height: 14),
      Row(
        children: [
          _stat('${summary.subscribed}', 'Subscribed'),
          const SizedBox(width: 10),
          _stat('${summary.pending}', 'Pending'),
          const SizedBox(width: 10),
          _stat('${summary.availablePercent}%', 'Credit'),
        ],
      ),
      const SizedBox(height: 10),
      Text(
        summary.availablePercent >= 100
            ? 'You have ${summary.monthsAvailable} free month'
                  '${summary.monthsAvailable == 1 ? '' : 's'} ready. '
                  'Every 4 subscribed referrals adds another month.'
            : nextReward == 0
            ? 'Every 4 subscribed referrals gives you 100% off one month. '
                  '8 gives you two months.'
            : '${4 - (summary.subscribed % 4)} more subscribed referral'
                  '${4 - (summary.subscribed % 4) == 1 ? '' : 's'} until your '
                  'next free month.',
        style: AppText.caption.copyWith(color: AppColors.textTertiary),
      ),
      if (summary.availableCents > 0) ...[
        const SizedBox(height: 18),
        _withdrawCard(summary),
      ],
      const SizedBox(height: 22),
      Text('Your referrals', style: AppText.title),
      const SizedBox(height: 8),
      if (summary.referrals.isEmpty)
        Text(
          'No one has used your code yet. Share it to get started.',
          style: AppText.caption.copyWith(color: AppColors.textTertiary),
        )
      else
        for (final entry in summary.referrals) _referralTile(entry),
    ];
  }

  Widget _codeCard(ReferralSummary summary) {
    final display = ReferralLink.pretty(summary.code);
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            AppColors.accent.withValues(alpha: 0.22),
            AppColors.surface2,
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.accent.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Your referral code', style: AppText.caption),
          const SizedBox(height: 6),
          SelectableText(
            display,
            style: AppText.title.copyWith(
              color: Colors.white,
              fontSize: 28,
              letterSpacing: 3,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Share it with anyone. You earn 25% off for each person who '
            'subscribes with it.',
            style: AppText.caption.copyWith(color: AppColors.textSecondary),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              FilledButton.icon(
                onPressed: () => _copy(display),
                icon: const Icon(Icons.copy_rounded, size: 18),
                label: const Text('Copy'),
              ),
              const SizedBox(width: 10),
              OutlinedButton.icon(
                onPressed: () => _share(summary.code),
                icon: const Icon(Icons.share_rounded, size: 18),
                label: const Text('Share'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _withdrawCard(ReferralSummary summary) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withValues(alpha: 0.10)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Cash value', style: AppText.caption),
          const SizedBox(height: 4),
          Text(
            '\$${(summary.availableCents / 100).toStringAsFixed(2)}',
            style: AppText.title.copyWith(color: Colors.white),
          ),
          const SizedBox(height: 4),
          Text(
            'Withdrawing clears your credit, so your next month is charged at '
            'full price.',
            style: AppText.caption.copyWith(color: AppColors.textTertiary),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: _busy ? null : () => _withdraw(summary),
              icon: const Icon(Icons.account_balance_outlined, size: 18),
              label: const Text('Withdraw to bank'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _applyCard() {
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
          Text('Got a friend\'s code?', style: AppText.title),
          const SizedBox(height: 4),
          Text(
            'Apply it before you subscribe. Your friend earns 25% when you '
            'subscribe.',
            style: AppText.caption.copyWith(color: AppColors.textTertiary),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _codeCtrl,
                  textCapitalization: TextCapitalization.characters,
                  decoration: const InputDecoration(
                    hintText: 'ZANG-XXXXXX',
                    isDense: true,
                  ),
                  onSubmitted: (_) => _applyCode(),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(
                onPressed: _busy ? null : _applyCode,
                child: const Text('Apply'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _stat(String value, String label) => Expanded(
    child: Container(
      padding: const EdgeInsets.symmetric(vertical: 14),
      decoration: BoxDecoration(
        color: AppColors.surface2,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        children: [
          Text(value, style: AppText.title.copyWith(color: Colors.white)),
          const SizedBox(height: 2),
          Text(
            label,
            style: AppText.caption.copyWith(color: AppColors.textTertiary),
          ),
        ],
      ),
    ),
  );

  Widget _referralTile(ReferralEntry entry) => Container(
    margin: const EdgeInsets.only(bottom: 8),
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: 0.04),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Row(
      children: [
        Icon(
          entry.subscribed
              ? Icons.check_circle_rounded
              : Icons.hourglass_empty_rounded,
          color: entry.subscribed ? AppColors.accent : AppColors.textTertiary,
          size: 20,
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(entry.label, style: AppText.body),
              Text(
                entry.subscribed
                    ? 'Subscribed · ${entry.percent}% earned'
                    : 'Waiting for their first subscription',
                style: AppText.caption.copyWith(color: AppColors.textTertiary),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _notice(String text) => Container(
    margin: const EdgeInsets.only(bottom: 12),
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: AppColors.accent.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Text(
      text,
      style: AppText.caption.copyWith(color: AppColors.textSecondary),
    ),
  );
}

class _WithdrawalSheet extends StatefulWidget {
  const _WithdrawalSheet({required this.availableCents});

  final int availableCents;

  @override
  State<_WithdrawalSheet> createState() => _WithdrawalSheetState();
}

class _WithdrawalSheetState extends State<_WithdrawalSheet> {
  final _searchCtrl = TextEditingController();
  final _accountCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();
  BankOption? _bank;
  bool _busy = false;

  @override
  void dispose() {
    _searchCtrl.dispose();
    _accountCtrl.dispose();
    _nameCtrl.dispose();
    super.dispose();
  }

  List<BankOption> get _filtered {
    final q = _searchCtrl.text.trim().toLowerCase();
    if (q.isEmpty) return _kBanks;
    return _kBanks
        .where((b) => b.name.toLowerCase().contains(q))
        .toList(growable: false);
  }

  Future<void> _submit() async {
    final bank = _bank;
    final account = _accountCtrl.text.trim();
    final name = _nameCtrl.text.trim();
    if (bank == null || account.isEmpty || name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Choose your bank and fill both fields.')),
      );
      return;
    }
    setState(() => _busy = true);
    final result = await sl<SubscriptionApi>().requestReferralWithdrawal(
      bankCode: bank.code,
      bankName: bank.name,
      accountNumber: account,
      accountName: name,
    );
    if (!mounted) return;
    setState(() => _busy = false);
    Navigator.of(context).pop(result);
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(18, 18, 18, 18 + bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Withdraw referral earnings', style: AppText.title),
          const SizedBox(height: 4),
          Text(
            'Balance: \$${(widget.availableCents / 100).toStringAsFixed(2)}. '
            'Withdrawing clears all available credit.',
            style: AppText.caption.copyWith(color: AppColors.textTertiary),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _searchCtrl,
            decoration: const InputDecoration(
              hintText: 'Search your bank',
              prefixIcon: Icon(Icons.search_rounded),
              isDense: true,
            ),
            onChanged: (_) => setState(() {}),
          ),
          if (_bank == null) ...[
            const SizedBox(height: 8),
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 220),
              child: ListView(
                shrinkWrap: true,
                children: [
                  for (final bank in _filtered)
                    ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text(bank.name),
                      onTap: () => setState(() => _bank = bank),
                    ),
                ],
              ),
            ),
          ] else ...[
            const SizedBox(height: 10),
            Row(
              children: [
                const Icon(Icons.account_balance_rounded, size: 18),
                const SizedBox(width: 8),
                Expanded(child: Text(_bank!.name)),
                TextButton(
                  onPressed: () => setState(() => _bank = null),
                  child: const Text('Change'),
                ),
              ],
            ),
            const SizedBox(height: 6),
            TextField(
              controller: _accountCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Account number',
                isDense: true,
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _nameCtrl,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Account name',
                isDense: true,
              ),
            ),
          ],
          const SizedBox(height: 18),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: _busy || _bank == null ? null : _submit,
              child: Text(_busy ? 'Requesting…' : 'Request withdrawal'),
            ),
          ),
        ],
      ),
    );
  }
}

const List<BankOption> _kBanks = [
  BankOption('044', 'Access Bank'),
  BankOption('063', 'Access Bank (Diamond)'),
  BankOption('035', 'ALAT by Wema'),
  BankOption('50931', 'Carbon'),
  BankOption('023', 'Citibank Nigeria'),
  BankOption('559', 'Coronation Merchant Bank'),
  BankOption('050', 'Ecobank Nigeria'),
  BankOption('084', 'Enterprise Bank'),
  BankOption('51318', 'FairMoney'),
  BankOption('070', 'Fidelity Bank'),
  BankOption('011', 'First Bank of Nigeria'),
  BankOption('214', 'First City Monument Bank'),
  BankOption('501', 'FSDH Merchant Bank'),
  BankOption('00103', 'Globus Bank'),
  BankOption('100022', 'GoMoney'),
  BankOption('058', 'Guaranty Trust Bank'),
  BankOption('030', 'Heritage Bank'),
  BankOption('301', 'Jaiz Bank'),
  BankOption('082', 'Keystone Bank'),
  BankOption('50211', 'Kuda Bank'),
  BankOption('303', 'Lotus Bank'),
  BankOption('50515', 'Moniepoint MFB'),
  BankOption('526', 'Parallex Bank'),
  BankOption('999991', 'PalmPay'),
  BankOption('999992', 'OPay'),
  BankOption('076', 'Polaris Bank'),
  BankOption('101', 'Providus Bank'),
  BankOption('221', 'Stanbic IBTC Bank'),
  BankOption('068', 'Standard Chartered Bank'),
  BankOption('232', 'Sterling Bank'),
  BankOption('100', 'Suntrust Bank'),
  BankOption('032', 'Union Bank of Nigeria'),
  BankOption('033', 'United Bank for Africa'),
  BankOption('215', 'Unity Bank'),
  BankOption('566', 'VFD Microfinance Bank'),
  BankOption('035', 'Wema Bank'),
  BankOption('057', 'Zenith Bank'),
];
