import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:watch_app/core/share/invite_clipboard.dart';
import 'package:watch_app/core/share/referral_invite.dart';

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

  group('pendingCode', () {
    late FakeSubscriptionApi api;
    late _MemoryStore pending;
    late _MemoryPrompted prompted;
    late ReferralInvite invite;
    late List<String> clipboard;

    setUp(() {
      api = FakeSubscriptionApi();
      pending = _MemoryStore();
      prompted = _MemoryPrompted();
      clipboard = [];
      invite = ReferralInvite(api: api, store: pending, notify: (_) {});
    });

    InviteClipboard build() => InviteClipboard(
      invite: invite,
      readClipboard: () async => clipboard.isEmpty ? null : clipboard.single,
      store: prompted,
    );

    test('returns the code on the clipboard for the field to start from',
        () async {
      clipboard.add('https://edgesenterprise.com/join?c=ZANG-ABC123');

      expect(await build().pendingCode(), 'ZANGABC123');
    });

    test('returns it once, so a field cleared on purpose stays cleared',
        () async {
      clipboard.add('https://edgesenterprise.com/join?c=ZANG-ABC123');

      expect(await build().pendingCode(), 'ZANGABC123');
      expect(await build().pendingCode(), isNull);
    });

    test('stays quiet while another invite is already parked', () async {
      pending.code = 'ZANGPENDING';
      clipboard.add('https://edgesenterprise.com/join?c=ZANG-ABC123');

      expect(await build().pendingCode(), isNull);
      expect(prompted.code, isNull);
    });

    test('returns nothing when the clipboard holds no invite', () async {
      clipboard.add('just some text');

      expect(await build().pendingCode(), isNull);
      expect(prompted.code, isNull);
    });

    test('survives a clipboard the platform refuses to read', () async {
      final clipboardService = InviteClipboard(
        invite: invite,
        readClipboard: () async => throw PlatformException(code: 'denied'),
        store: prompted,
      );

      expect(await clipboardService.pendingCode(), isNull);
    });
  });
}
