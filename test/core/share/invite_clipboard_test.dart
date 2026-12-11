import 'package:flutter_test/flutter_test.dart';
import 'package:watch_app/core/share/invite_clipboard.dart';
import 'package:watch_app/core/share/referral_invite.dart';
import 'package:watch_app/core/subscription/subscription_models.dart';

import '../../support/fake_subscription_api.dart';

class _MemoryStore implements PendingReferralStore {
  String? code;

  @override
  Future<String?> read() async => code;

  @override
  Future<void> write(String value) async => code = value;

  @override
  Future<void> clear() async => code = null;
}

class _MemoryPrompted implements PromptedCodeStore {
  String? code;

  @override
  Future<String?> read() async => code;

  @override
  Future<void> write(String value) async => code = value;
}

void main() {
  group('extract', () {
    test('reads the code out of the invite link', () {
      expect(
        InviteClipboard.extract('https://edgesenterprise.com/join?c=ZANG-ABC123'),
        'ZANGABC123',
      );
    });

    test('finds the link inside a share message', () {
      expect(
        InviteClipboard.extract(
          'Join me on Zangetsu: https://edgesenterprise.com/join?c=ZANG-ABC123',
        ),
        'ZANGABC123',
      );
    });

    test('ignores a sentence period after the link', () {
      expect(
        InviteClipboard.extract('Watch this. https://edgesenterprise.com/join?c=ZANG-ABC123.'),
        'ZANGABC123',
      );
    });

    test('reads the deeplink form', () {
      expect(
        InviteClipboard.extract('zangetsu://referral?code=ZANGABC123'),
        'ZANGABC123',
      );
    });

    test('reads a bare code', () {
      expect(InviteClipboard.extract('ZANG-ABC123'), 'ZANGABC123');
    });

    test('ignores an ordinary link', () {
      expect(
        InviteClipboard.extract('https://edgesenterprise.com/pricing?c=ZANG-ABC123'),
        isNull,
      );
    });

    test('ignores text with no code', () {
      expect(InviteClipboard.extract('hello, world'), isNull);
      expect(InviteClipboard.extract(''), isNull);
      expect(InviteClipboard.extract(null), isNull);
    });
  });

  group('offer', () {
    late FakeSubscriptionApi api;
    late _MemoryStore pending;
    late _MemoryPrompted prompted;
    late ReferralInvite invite;
    late List<String> clipboard;
    late List<String> asked;

    setUp(() {
      api = FakeSubscriptionApi();
      pending = _MemoryStore();
      prompted = _MemoryPrompted();
      clipboard = [];
      asked = [];
      invite = ReferralInvite(api: api, store: pending, notify: (_) {});
    });

    InviteClipboard build({required bool answer}) => InviteClipboard(
      invite: invite,
      readClipboard: () async => clipboard.isEmpty ? null : clipboard.single,
      store: prompted,
      confirm: (code) async {
        asked.add(code);
        return answer;
      },
    );

    test('applies the code it found when the person agrees', () async {
      api.referralResult = const ReferralResult(ok: true);
      clipboard.add('https://edgesenterprise.com/join?c=ZANG-ABC123');

      await build(answer: true).offer();

      expect(api.lastReferralCode, 'ZANGABC123');
      expect(pending.code, isNull);
    });

    test('does not apply it when the person declines', () async {
      clipboard.add('https://edgesenterprise.com/join?c=ZANG-ABC123');

      await build(answer: false).offer();

      expect(api.lastReferralCode, isNull);
    });

    test('asks once per code, not on every launch', () async {
      clipboard.add('https://edgesenterprise.com/join?c=ZANG-ABC123');
      await build(answer: false).offer();
      await build(answer: false).offer();

      expect(asked, ['ZANGABC123']);
      expect(prompted.code, 'ZANGABC123');
    });

    test('stays quiet while another invite is already parked', () async {
      pending.code = 'ZANGPENDING';
      clipboard.add('https://edgesenterprise.com/join?c=ZANG-ABC123');

      await build(answer: true).offer();

      expect(asked, isEmpty);
      expect(prompted.code, isNull);
      expect(api.lastReferralCode, isNull);
    });

    test('does nothing when the clipboard holds no invite', () async {
      clipboard.add('just some text');

      await build(answer: true).offer();

      expect(asked, isEmpty);
      expect(prompted.code, isNull);
      expect(api.lastReferralCode, isNull);
    });
  });
}
