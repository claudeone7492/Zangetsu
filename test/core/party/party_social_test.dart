import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:watch_app/core/party/party_dm.dart';
import 'package:watch_app/core/party/party_social.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    PartySocial.me.value = null;
    PartySocial.friends.value = const [];
    PartySocial.blocked.value = <String>{};
    await PartySocial.load();
  });

  group('codes', () {
    test('a code is six readable characters and stable for one id', () {
      final code = PartySocial.codeFor('install-1');
      expect(code, hasLength(6));
      expect(code, matches(RegExp(r'^[2-9A-HJ-NP-Z]{6}$')));
      expect(PartySocial.codeFor('install-1'), code);
      expect(PartySocial.codeFor('install-2'), isNot(code));
    });

    test('codes normalise past how they were typed', () {
      expect(PartySocial.normaliseCode(' ab-12 c9 '), 'AB12C9');
    });
  });

  group('friends', () {
    test('adding a friend keeps the code and refuses duplicates', () async {
      final mine = PartySocial.me.value!.code;
      final code = mine == 'ABCDEF' ? 'GHJKLM' : 'ABCDEF';

      expect(await PartySocial.addFriend(code), isTrue);
      expect(await PartySocial.addFriend('ab-cd-ef'), isFalse);
      expect(PartySocial.friends.value.single.code, 'ABCDEF');
      expect(PartySocial.isFriend('abcdef'), isTrue);
    });

    test('your own code is not a friend', () async {
      final mine = PartySocial.me.value!.code;
      expect(await PartySocial.addFriend(mine), isFalse);
      expect(PartySocial.friends.value, isEmpty);
    });

    test('a friend seen in the lobby gains their name', () async {
      await PartySocial.addFriend('ABCDEF');
      await PartySocial.learnProfile(
        const PartyProfile(id: 'peer-1', name: 'Boss', code: 'ABCDEF'),
      );

      expect(PartySocial.friends.value.single.name, 'Boss');
      expect(PartySocial.friends.value.single.id, 'peer-1');
    });

    test('blocking drops the friend and outranks the list', () async {
      await PartySocial.addFriend('ABCDEF');
      await PartySocial.block('ab-cd-ef');

      expect(PartySocial.friends.value, isEmpty);
      expect(PartySocial.isBlocked('ABCDEF'), isTrue);

      await PartySocial.unblock('ABCDEF');
      expect(PartySocial.isBlocked('ABCDEF'), isFalse);
    });

    test('a rename reaches the notifier listeners', () async {
      var seen = '';
      void listen() => seen = PartySocial.me.value?.name ?? '';
      PartySocial.me.addListener(listen);
      addTearDown(() => PartySocial.me.removeListener(listen));

      await PartySocial.rename('Boss');

      expect(seen, 'Boss');
    });

    test(
      'a rename is kept and falls back to the guest name when blank',
      () async {
        await PartySocial.rename('Boss');
        expect(PartySocial.me.value!.name, 'Boss');

        await PartySocial.rename('   ');
        expect(PartySocial.me.value!.name, startsWith('Guest '));
      },
    );
  });

  group('dm thread', () {
    DmMessage message(String id, {Duration ago = Duration.zero}) => DmMessage(
      id: id,
      from: 'a',
      to: 'b',
      body: id,
      at: DateTime.now().subtract(ago),
    );

    test('the same message arriving twice is kept once', () {
      final thread = DmThread('pair');
      expect(thread.add(message('one')), isTrue);
      expect(thread.add(message('one')), isFalse);
      expect(thread.messages, hasLength(1));
    });

    test('messages older than a day are refused and pruned', () {
      final thread = DmThread('pair');
      expect(
        thread.add(message('old', ago: const Duration(hours: 25))),
        isFalse,
      );

      thread.add(message('fresh'));
      thread.messages.insert(
        0,
        message('stale', ago: const Duration(hours: 25)),
      );
      expect(thread.prune(), isTrue);
      expect(thread.messages.map((m) => m.id), ['fresh']);
    });

    test('a thread round-trips through disk', () async {
      final thread = DmThread.forPair('a', 'b');
      thread.add(message('one'));
      thread.add(message('two'));
      await thread.save();

      final read = DmThread.forPair('b', 'a');
      await read.load();

      expect(read.messages.map((m) => m.body), ['one', 'two']);
    });
  });
}
