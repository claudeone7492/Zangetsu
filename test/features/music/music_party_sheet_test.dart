import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:watch_app/core/music/music_track.dart';
import 'package:watch_app/features/music/music_party.dart';
import 'package:watch_app/features/music/music_party_sheet.dart';
import 'package:watch_app/features/watch_together/music_room_channel.dart';
import 'package:watch_app/features/watch_together/party_music_session.dart';
import 'package:watch_app/l10n/app_localizations.dart';

class _Wire implements MusicRoomChannel {
  final sent = <PartyEvent>[];
  final _in = StreamController<PartyEvent>.broadcast();

  @override
  Future<void> send(
    String code,
    String event,
    Map<String, dynamic> payload,
  ) async => sent.add(PartyEvent(event, payload));

  @override
  Stream<PartyEvent> watch(String code, {required List<String> events}) =>
      _in.stream.where((e) => events.contains(e.event));

  @override
  Future<void> leave(String code) async {}
}

class _Player extends ChangeNotifier implements MusicRoomTarget {
  _Player(this.track);

  MusicTrack? track;
  @override
  Duration position = Duration.zero;
  @override
  bool playing = false;
  @override
  double rate = 1;

  @override
  MusicTrack? get current => track;

  @override
  set gate(bool Function(String action, Duration? at)? gate) {}

  @override
  Future<void> open(MusicTrack next, {Duration? at}) async {
    track = next;
    position = at ?? Duration.zero;
    notifyListeners();
  }

  @override
  Future<void> play() async => playing = true;

  @override
  Future<void> pause() async => playing = false;

  @override
  Future<void> seek(Duration at) async => position = at;

  @override
  Future<void> setRate(double value) async => rate = value;
}

MusicTrack _track() => const MusicTrack(
  id: 'a',
  title: 'Night Drive',
  artist: 'Someone',
  album: 'Album',
  coverUrl: '',
  durationSeconds: 180,
);

Future<void> _openSheet(WidgetTester tester, MusicParty party) async {
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: TextButton(
              onPressed: () => showMusicPartySheet(context, party: party),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('an idle sheet offers both ways into a room', (tester) async {
    final party = MusicParty(channel: _Wire(), target: _Player(_track()));
    await _openSheet(tester, party);

    expect(find.text('Listen together'), findsOneWidget);
    expect(find.text('Start a room'), findsOneWidget);
    expect(find.text('Room code'), findsOneWidget);
  });

  testWidgets('starting a room shows the code the others type', (tester) async {
    final party = MusicParty(channel: _Wire(), target: _Player(_track()));
    await _openSheet(tester, party);

    await tester.tap(find.text('Start a room'));
    // A host publishes on a beat, and every beat rebuilds the sheet, so this
    // screen never becomes "settled" — pump a couple of frames instead.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    final session = party.session!;
    expect(party.active, isTrue);
    expect(session.isDj, isTrue);
    expect(find.text(session.code), findsOneWidget);
    expect(find.text('Leave the room'), findsOneWidget);
    expect(find.textContaining('This device is the DJ'), findsOneWidget);

    await party.leave();
  });

  testWidgets('a short code is refused with the reason', (tester) async {
    final party = MusicParty(channel: _Wire(), target: _Player(_track()));
    await _openSheet(tester, party);

    await tester.enterText(find.byType(TextField), '12');
    await tester.tap(find.text('Connect'));
    await tester.pumpAndSettle();

    expect(party.active, isFalse);
    expect(find.textContaining('6 digits'), findsOneWidget);
  });

  testWidgets('with nothing playing there is no room to start', (tester) async {
    final party = MusicParty(channel: _Wire(), target: _Player(null));
    await _openSheet(tester, party);

    await tester.tap(find.text('Start a room'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(party.active, isFalse);
    expect(find.text('Play something first.'), findsOneWidget);
  });
}
