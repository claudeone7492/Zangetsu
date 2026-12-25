import 'package:flutter_test/flutter_test.dart';
import 'package:watch_app/core/radio/radio_library.dart';
import 'package:watch_app/core/radio/radio_station.dart';

const _station = RadioStation(
  id: 'somafm:groovesalad',
  name: 'SomaFM: Groove Salad',
  streamUrl: 'https://ice1.somafm.com/groovesalad-128-mp3',
  source: 'somafm',
);

void main() {
  setUp(RadioLibrary.debugReset);

  test('a station can be favourited and un-favourited', () async {
    expect(RadioLibrary.isFavorite(_station.id), isFalse);

    await RadioLibrary.toggleFavorite(_station);
    expect(RadioLibrary.isFavorite(_station.id), isTrue);
    expect(RadioLibrary.favorites.value, [_station]);

    await RadioLibrary.toggleFavorite(_station);
    expect(RadioLibrary.isFavorite(_station.id), isFalse);
    expect(RadioLibrary.favorites.value, isEmpty);
  });

  test(
    'recents hold one entry per station, newest first, capped at 30',
    () async {
      for (var i = 0; i < 35; i++) {
        await RadioLibrary.recordRecent(
          RadioStation(id: 'rb:$i', name: '$i', streamUrl: 'https://s/$i'),
        );
      }
      await RadioLibrary.recordRecent(_station);

      expect(RadioLibrary.recents.value, hasLength(30));
      expect(RadioLibrary.recents.value.first.id, _station.id);

      // Playing it again moves it up instead of duplicating it.
      await RadioLibrary.recordRecent(
        const RadioStation(id: 'rb:1', name: '1', streamUrl: 'https://s/1'),
      );
      expect(RadioLibrary.recents.value.first.id, 'rb:1');
      expect(RadioLibrary.recents.value.where((s) => s.id == 'rb:1').length, 1);
    },
  );

  test('custom streams can be added and removed', () async {
    final custom = RadioStation.custom(
      name: 'My Stream',
      streamUrl: 'https://example.com/live.mp3',
    );
    await RadioLibrary.addCustom(custom);
    expect(RadioLibrary.custom.value.single.name, 'My Stream');
    expect(custom.id, startsWith('custom:'));

    await RadioLibrary.removeCustom(custom.id);
    expect(RadioLibrary.custom.value, isEmpty);
  });

  test('clearing recents empties the list', () async {
    await RadioLibrary.recordRecent(_station);
    await RadioLibrary.clearRecents();
    expect(RadioLibrary.recents.value, isEmpty);
  });
}
