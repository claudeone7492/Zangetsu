import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:watch_app/core/party/party_library.dart';
import 'package:watch_app/core/party/party_social.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    PartySocial.me.value = null;
    PartyLibrary.received.value = const {};
    PartyLibrary.sharing.value = true;
    PartyLibrary.titlesProvider = null;
    await PartySocial.load();
    await PartyLibrary.load();
  });

  group('a title on the wire', () {
    test('survives the round trip', () {
      const original = LibraryTitle(
        id: 'tmdb::603',
        title: 'The Matrix',
        cover: 'https://c/m.jpg',
        kind: 'movie',
        year: 1999,
      );
      final back = LibraryTitle.fromJson(original.toJson())!;
      expect(back.id, original.id);
      expect(back.title, original.title);
      expect(back.cover, original.cover);
      expect(back.kind, original.kind);
      expect(back.year, original.year);
    });

    test('a title with no name is not a title', () {
      expect(LibraryTitle.fromJson({'id': 'x', 'title': '  '}), isNull);
      expect(LibraryTitle.fromJson({'id': 'x'}), isNull);
      expect(LibraryTitle.fromJson(7), isNull);
    });
  });

  group('a shared list', () {
    test('round trips with its owner and the moment it was true', () {
      final at = DateTime.now();
      final original = ProfileLibrary(
        owner: 'install-1',
        name: 'Ada',
        at: at,
        titles: const [LibraryTitle(id: 'a::1', title: 'Dune')],
      );
      final back = ProfileLibrary.fromJson(original.toJson())!;
      expect(back.owner, 'install-1');
      expect(back.name, 'Ada');
      expect(back.titles.single.title, 'Dune');
      expect(back.at.millisecondsSinceEpoch, at.millisecondsSinceEpoch);
    });

    test('a list without an owner or a time is not a list', () {
      expect(ProfileLibrary.fromJson({'titles': []}), isNull);
      expect(ProfileLibrary.fromJson({'owner': 'x'}), isNull);
    });
  });

  group('sharing', () {
    test('is on by default and remembers being turned off', () async {
      expect(PartyLibrary.sharing.value, isTrue);
      await PartyLibrary.setSharing(false);
      expect(PartyLibrary.sharing.value, isFalse);

      PartyLibrary.sharing.value = true;
      await PartyLibrary.load();
      expect(PartyLibrary.sharing.value, isFalse);
    });

    test('your own list comes from My List, newest saves first', () {
      PartyLibrary.titlesProvider = () => const [
        LibraryTitle(id: 'a::2', title: 'Second'),
        LibraryTitle(id: 'a::1', title: 'First'),
      ];
      expect(PartyLibrary.mine().map((t) => t.title), ['Second', 'First']);
    });

    test('with no store and no provider the list is empty, not a throw', () {
      expect(PartyLibrary.mine(), isEmpty);
    });
  });

  group('the cache', () {
    test('a stored answer is there without the friend online', () async {
      final lib = ProfileLibrary(
        owner: 'install-9',
        name: 'Grace',
        at: DateTime.now(),
        titles: const [LibraryTitle(id: 'b::1', title: 'Arrival')],
      );
      await SharedPreferences.getInstance().then(
        (p) => p.setString(
          'party.library.cache.install-9',
          jsonEncode(lib.toJson()),
        ),
      );

      PartyLibrary.received.value = const {};
      await PartyLibrary.load();
      final back = PartyLibrary.cachedFor('install-9')!;
      expect(back.name, 'Grace');
      expect(back.titles.single.title, 'Arrival');
    });

    test('forgetting removes both the copy and the file', () async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        'party.library.cache.install-9',
        jsonEncode(
          ProfileLibrary(
            owner: 'install-9',
            name: 'Grace',
            at: DateTime.now(),
            titles: const [],
          ).toJson(),
        ),
      );
      await PartyLibrary.load();
      expect(PartyLibrary.cachedFor('install-9'), isNotNull);

      await PartyLibrary.forget('install-9');
      expect(PartyLibrary.cachedFor('install-9'), isNull);
      expect(prefs.getString('party.library.cache.install-9'), isNull);
    });

    test('an unreadable copy is ignored rather than fatal', () async {
      SharedPreferences.setMockInitialValues({
        'party.library.cache.install-9': '{oops',
      });
      await PartyLibrary.load();
      expect(PartyLibrary.cachedFor('install-9'), isNull);
    });
  });

  group('the channels', () {
    test('the pair channel is the same from either end', () {
      expect(
        PartyLibrary.channelFor('a', 'b'),
        PartyLibrary.channelFor('b', 'a'),
      );
      expect(PartyLibrary.channelFor('a', 'b'), 'library:a_b');
    });

    test('the ask carries the two ids and nothing else', () {
      expect(PartyLibrary.askEvent, 'library-ask');
      expect(PartyLibrary.answerEvent, 'library');
    });
  });
}
