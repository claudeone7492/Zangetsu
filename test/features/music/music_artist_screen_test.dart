import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:watch_app/core/music/music_track.dart';
import 'package:watch_app/features/music/music_artist_screen.dart';
import 'package:watch_app/l10n/app_localizations.dart';

MusicTrack _track(int n, {String artist = 'Nova', String artistId = 'a1'}) =>
    MusicTrack(
      id: 't$n',
      title: 'Song $n',
      artist: artist,
      artistId: artistId,
      album: 'Album $n',
      coverUrl: '',
      durationSeconds: 180,
    );

MusicArtist _artist(String id, String name, {int fans = 0}) =>
    MusicArtist(id: id, name: name, pictureUrl: '', fanCount: fans);

MusicArtistDetails _details({
  int tracks = 7,
  int albums = 2,
  int related = 2,
}) => MusicArtistDetails(
  artist: _artist('a1', 'Nova', fans: 2400000),
  topTracks: [for (var i = 1; i <= tracks; i++) _track(i)],
  albums: [
    for (var i = 1; i <= albums; i++)
      MusicAlbum(
        id: 'al$i',
        title: 'Record $i',
        artistName: 'Unknown Artist',
        coverUrl: '',
        releaseDate: '202${i}-05-01',
      ),
  ],
  relatedArtists: [
    for (var i = 1; i <= related; i++) _artist('r$i', 'Related $i'),
  ],
);

Future<void> _open(
  WidgetTester tester, {
  // A tall window so the lazy list builds every shelf without scrolling.
  Size size = const Size(900, 2600),
  required Future<MusicArtistDetails?> Function(String id) load,
  Future<void> Function(List<MusicTrack> tracks, {bool shuffled})? play,
  String name = 'Nova',
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: MusicArtistScreen(
        artistId: 'a1',
        name: name,
        load: load,
        play: play,
        openPlayer: false,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('the header leads with who it is and how big they are', (
    tester,
  ) async {
    await _open(tester, load: (_) async => _details());

    expect(find.text('ARTIST'), findsOneWidget);
    expect(find.text('Nova'), findsNWidgets(2)); // title bar and header
    expect(find.text('2.4M fans'), findsOneWidget);
    expect(find.text('Play'), findsOneWidget);
    expect(find.text('Shuffle'), findsOneWidget);
  });

  testWidgets('popular starts at five and can open up', (tester) async {
    await _open(tester, load: (_) async => _details(tracks: 7));

    expect(find.text('Song 5'), findsOneWidget);
    expect(find.text('Song 6'), findsNothing);
    expect(find.text('Show all 7'), findsOneWidget);

    await tester.tap(find.text('Show all 7'));
    await tester.pumpAndSettle();

    expect(find.text('Song 7'), findsOneWidget);
    expect(find.text('Show less'), findsOneWidget);
  });

  testWidgets('the discography names the artist when the album does not', (
    tester,
  ) async {
    await _open(tester, load: (_) async => _details());

    expect(find.text('Albums'), findsOneWidget);
    expect(find.text('Record 1'), findsOneWidget);
    expect(find.text('Nova · 2021'), findsOneWidget);
  });

  testWidgets('fans also like opens another artist', (tester) async {
    final asked = <String>[];
    await _open(
      tester,
      load: (id) async {
        asked.add(id);
        return id == 'r1'
            ? _details(tracks: 2, albums: 0, related: 0)
            : _details();
      },
    );

    await tester.tap(find.text('Related 1'));
    await tester.pumpAndSettle();

    expect(asked, ['a1', 'r1']);
    expect(find.text('Song 1'), findsOneWidget);
    expect(find.text('Albums'), findsNothing);
  });

  testWidgets('playing the artist hands the whole list to the player', (
    tester,
  ) async {
    final played = <List<MusicTrack>>[];
    final shuffles = <bool>[];
    await _open(
      tester,
      load: (_) async => _details(tracks: 3),
      play: (tracks, {shuffled = false}) async {
        played.add(tracks);
        shuffles.add(shuffled);
      },
    );

    await tester.tap(find.text('Shuffle'));
    await tester.pumpAndSettle();

    expect(played.single.length, 3);
    expect(shuffles.single, isTrue);
  });

  testWidgets('a failed load says so and asks again on retry', (tester) async {
    var calls = 0;
    await _open(
      tester,
      load: (_) async {
        calls++;
        return calls == 1 ? null : _details(tracks: 1, albums: 0, related: 0);
      },
    );

    expect(find.text("Couldn't load this artist"), findsOneWidget);
    expect(find.text('Song 1'), findsNothing);

    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(calls, 2);
    expect(find.text('Song 1'), findsOneWidget);
  });

  testWidgets('the name shows while the request is still out', (tester) async {
    tester.view.physicalSize = const Size(900, 2600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: MusicArtistScreen(
          artistId: 'a1',
          name: 'Nova',
          load: (_) => Future.delayed(
            const Duration(seconds: 1),
            () => _details(tracks: 1),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Nova'), findsWidgets);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(find.text('Song 1'), findsOneWidget);
  });

  testWidgets('a name from a shelf row is looked up, then loaded', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(900, 2600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final asked = <String>[];
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: MusicArtistScreen(
          artistId: '',
          name: 'Nova',
          resolveName: (name) async {
            asked.add(name);
            return _artist('a1', 'Nova');
          },
          load: (id) async {
            expect(id, 'a1');
            return _details(tracks: 1, albums: 0, related: 0);
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(asked, ['Nova']);
    expect(find.text('Song 1'), findsOneWidget);
  });

  testWidgets('a name the catalogue has never heard of is not an error', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(900, 2600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    var loads = 0;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: MusicArtistScreen(
          artistId: '',
          name: 'Nobody At All',
          resolveName: (_) async => null,
          load: (_) async {
            loads++;
            return _details(tracks: 1);
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(loads, 0);
    // The name is all that is known, so it is what the page shows.
    expect(find.text('Nobody At All'), findsWidgets);
    expect(find.text("Couldn't load this artist"), findsOneWidget);
  });
}
