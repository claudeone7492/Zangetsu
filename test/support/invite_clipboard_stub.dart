import 'package:get_it/get_it.dart';
import 'package:watch_app/core/share/invite_clipboard.dart';
import 'package:watch_app/core/share/referral_invite.dart';

import 'fake_subscription_api.dart';

class _MemoryPendingStore implements PendingReferralStore {
  String? _code;

  @override
  Future<String?> read() async => _code;

  @override
  Future<void> write(String code) async => _code = code;

  @override
  Future<void> clear() async => _code = null;
}

class _MemoryPromptedCodeStore implements PromptedCodeStore {
  String? _code;

  @override
  Future<String?> read() async => _code;

  @override
  Future<void> write(String code) async => _code = code;
}

/// The paywall's "Invited by" card resolves [InviteClipboard] from GetIt while
/// it is being built, so a test that mounts the paywall has to provide one.
/// With an empty clipboard and an empty store the card prefills nothing, which
/// is what these tests want: the offer, not the invite path.
void registerInviteClipboardStub() {
  final sl = GetIt.instance;
  if (sl.isRegistered<InviteClipboard>()) return;
  sl.registerLazySingleton<InviteClipboard>(
    () => InviteClipboard(
      invite: ReferralInvite(api: FakeSubscriptionApi(), store: _MemoryPendingStore()),
      readClipboard: () async => null,
      store: _MemoryPromptedCodeStore(),
    ),
  );
}
