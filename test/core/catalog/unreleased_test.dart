import 'package:flutter_test/flutter_test.dart';
import 'package:watch_app/core/catalog/unreleased.dart';
import 'package:watch_app/core/models/media_item.dart';
import 'package:watch_app/core/models/provider_info.dart';

MediaItem _item({int? year, String sourceId = 'tmdb'}) => MediaItem(
  id: '1',
  title: 'Title',
  url: 'https://example.test/1',
  type: ProviderType.movie,
  sourceId: sourceId,
  year: year,
);

void main() {
  final now = DateTime(2026, 6, 15);

  group('notOut', () {
    test('a title dated this year or earlier is out', () {
      expect(Unreleased.notOut(_item(year: 2026), now: now), isFalse);
      expect(Unreleased.notOut(_item(year: 2020), now: now), isFalse);
    });

    test('a title dated after this year is not out', () {
      expect(Unreleased.notOut(_item(year: 2027), now: now), isTrue);
    });

    test('a title with no year is taken as out', () {
      expect(Unreleased.notOut(_item(), now: now), isFalse);
    });
  });

  group('browsing', () {
    test('hidden while browsing keeps Search a superset', () {
      final l = [_item(year: 2026), _item(year: 2028)];
      expect(
        Unreleased.browsing(l, mode: UnreleasedMode.browse, now: now).length,
        1,
      );
      expect(
        Unreleased.searching(l, mode: UnreleasedMode.browse, now: now).length,
        2,
      );
    });

    test('hidden everywhere removes them from Search too', () {
      final l = [_item(year: 2026), _item(year: 2028)];
      expect(
        Unreleased.browsing(l, mode: UnreleasedMode.everywhere, now: now).length,
        1,
      );
      expect(
        Unreleased.searching(l, mode: UnreleasedMode.everywhere, now: now).length,
        1,
      );
    });

    test('shown keeps everything', () {
      final l = [_item(year: 2026), _item(year: 2028)];
      expect(
        Unreleased.browsing(l, mode: UnreleasedMode.show, now: now).length,
        2,
      );
      expect(
        Unreleased.searching(l, mode: UnreleasedMode.show, now: now).length,
        2,
      );
    });
  });

  test('addon items are recognised by their source id', () {
    expect(Unreleased.fromAddon(_item(sourceId: 'stremio')), isTrue);
    expect(Unreleased.fromAddon(_item(sourceId: 'addon:xyz')), isTrue);
    expect(Unreleased.fromAddon(_item(sourceId: 'tmdb')), isFalse);
  });
}
