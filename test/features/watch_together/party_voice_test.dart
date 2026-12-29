import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:watch_app/features/watch_together/voice/party_voice.dart';

void main() {
  group('who is heard', () {
    bool send({
      bool canTalk = true,
      bool noMic = false,
      bool deafened = false,
      bool ptt = false,
      bool talking = false,
      bool micOn = true,
    }) => PartyVoice.shouldSend(
      canTalk: canTalk,
      noMic: noMic,
      deafened: deafened,
      pushToTalk: ptt,
      talking: talking,
      micOn: micOn,
    );

    test('an open mic sends', () => expect(send(), isTrue));

    test('a muted mic sends nothing', () => expect(send(micOn: false), isFalse));

    test('deafened is silent, even with the mic switch on', () {
      expect(send(deafened: true), isFalse);
      expect(send(deafened: true, ptt: true, talking: true), isFalse);
    });

    test('no microphone is silent', () => expect(send(noMic: true), isFalse));

    test('no publish permission is silent', () {
      expect(send(canTalk: false), isFalse);
    });

    test('a silence from the room owner stops the mic', () {
      expect(
        PartyVoice.shouldSend(
          canTalk: true,
          noMic: false,
          deafened: false,
          pushToTalk: false,
          talking: false,
          micOn: true,
          silenced: true,
        ),
        isFalse,
        reason: 'muting someone for everyone has to hold even with the mic on',
      );
    });

    test('push to talk sends only while held', () {
      expect(send(ptt: true), isFalse);
      expect(send(ptt: true, talking: true), isTrue);
      // holding the key does not defeat a mute
      expect(send(ptt: true, talking: true, micOn: false), isTrue);
      expect(send(ptt: true, talking: true, deafened: true), isFalse);
    });
  });

  group('token source', () {
    test('reads url + token from the token endpoint reply', () {
      final c = VoiceCredentials.tryParse({'url': 'wss://lk.example', 'token': 'jwt'});
      expect(c?.url, 'wss://lk.example');
      expect(c?.token, 'jwt');
    });

    test('accepts the serverUrl / accessToken spellings', () {
      final c = VoiceCredentials.tryParse({
        'serverUrl': 'wss://a',
        'accessToken': 't',
      });
      expect(c?.token, 't');
      expect(
        VoiceCredentials.tryParse({'wsUrl': ' wss://b ', 'token': ' t ' })?.url,
        'wss://b',
      );
    });

    test('is null when either half is missing or blank', () {
      expect(VoiceCredentials.tryParse({'url': 'wss://x'}), isNull);
      expect(VoiceCredentials.tryParse({'token': 'x'}), isNull);
      expect(VoiceCredentials.tryParse({'url': ' ', 'token': 'x'}), isNull);
      expect(VoiceCredentials.tryParse('nope'), isNull);
      expect(VoiceCredentials.tryParse(null), isNull);
    });
  });

  test('the default call state is off and listening-ready', () {
    expect(PartyVoice.state.value, VoiceState.off);
    expect(PartyVoice.deafened.value, isFalse);
    expect(PartyVoice.inCall.value, isEmpty);
  });

  test('push-to-talk defaults to the backquote key', () {
    expect(PartyVoice.pttKey.value, LogicalKeyboardKey.backquote);
  });
}
