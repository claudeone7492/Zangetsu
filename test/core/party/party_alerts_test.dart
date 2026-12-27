import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:watch_app/core/party/party_alerts.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    PartyAlerts.dnd.value = false;
    PartyAlerts.openChats = 0;
    PartyMutes.muted.value = <String>{};
    await PartyAlerts.load();
  });

  group('policy', () {
    test('a message makes a sound when nothing silences it', () {
      expect(PartyAlerts.shouldAnnounce(fromId: 'friend'), isTrue);
    });

    test('a muted person makes none, and muting follows the id', () async {
      await PartyMutes.toggle('friend');
      expect(PartyMutes.has('friend'), isTrue);
      expect(PartyAlerts.shouldAnnounce(fromId: 'friend'), isFalse);
      expect(PartyAlerts.shouldAnnounce(fromId: 'other'), isTrue);

      await PartyMutes.toggle('friend');
      expect(PartyAlerts.shouldAnnounce(fromId: 'friend'), isTrue);
    });

    test('the conversation on screen is not news', () {
      expect(
        PartyAlerts.shouldAnnounce(fromId: 'f', chatVisible: true),
        isFalse,
      );
    });

    test('Do not disturb silences messages, arrivals and departures', () async {
      await PartyAlerts.setDnd(true);
      expect(PartyAlerts.shouldAnnounce(fromId: 'f'), isFalse);

      var played = 0;
      PartyAlerts.player = (_) async => played++;
      await PartyAlerts.announce(PartySound.message, fromId: 'f');
      await PartyAlerts.announce(PartySound.join);
      await PartyAlerts.announce(PartySound.connect);
      expect(played, 0);
    });

    test('a muted friend joining a room still gets a tone', () async {
      await PartyMutes.toggle('f');
      var played = <PartySound>[];
      PartyAlerts.player = (sound) async => played.add(sound);

      await PartyAlerts.announce(PartySound.message, fromId: 'f');
      await PartyAlerts.announce(PartySound.join);

      expect(played, [PartySound.join]);
    });
  });

  group('sounds', () {
    test(
      'every moment has a tone, and false is reserved for silence',
      () async {
        final played = <PartySound>[];
        PartyAlerts.player = (sound) async => played.add(sound);

        for (final sound in PartySound.values) {
          expect(
            await PartyAlerts.announce(sound, fromId: 'f'),
            isTrue,
            reason: '$sound should play',
          );
        }
        expect(played, PartySound.values);
      },
    );
  });

  group('persistence', () {
    test('mute list and Do not disturb survive a reload', () async {
      await PartyMutes.toggle('a');
      await PartyMutes.toggle('b');
      await PartyAlerts.setDnd(true);

      PartyMutes.muted.value = <String>{};
      PartyAlerts.dnd.value = false;
      await PartyAlerts.load();

      expect(PartyMutes.muted.value, {'a', 'b'});
      expect(PartyAlerts.dnd.value, isTrue);
    });
  });
}
