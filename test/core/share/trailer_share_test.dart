import 'package:flutter_test/flutter_test.dart';
import 'package:watch_app/core/models/media_item.dart';
import 'package:watch_app/core/models/provider_info.dart';
import 'package:watch_app/core/share/share_link.dart';
import 'package:watch_app/core/share/trailer_share.dart';

const _item = MediaItem(
  id: 'tmdb:550',
  title: 'Fight Club',
  url: 'https://www.themoviedb.org/movie/550',
  type: ProviderType.movie,
  sourceId: 'nuvio_vod',
  cover: 'https://image.tmdb.org/t/p/w500/poster.jpg',
);

void main() {
  group('trailerShareParams', () {
    test('sends the saved trailer together with the pill link', () {
      final params = trailerShareParams(
        item: _item,
        path: '/tmp/Zangetsu/Fight Club/Fight Club_Trailer.mp4',
        referral: 'ABC123',
      );

      expect(params.files, isNotNull);
      expect(params.files!.single.path, endsWith('Fight Club_Trailer.mp4'));
      expect(params.text, contains('Fight Club'));
      expect(params.text, contains(ShareLink.forItem(_item, referral: 'ABC123')));
      expect(params.text, contains('r=ABC123'));
    });

    test('falls back to the link alone when the save failed', () {
      final params = trailerShareParams(item: _item, path: null);

      expect(params.files ?? const [], isEmpty);
      expect(params.text, contains(ShareLink.forItem(_item)));
    });

    test('no referral means no r parameter, exactly like the pill', () {
      final params = trailerShareParams(item: _item, path: null);

      expect(params.text, isNot(contains('r=')));
      expect(params.text, ShareLink.shareText(_item));
    });
  });
}
