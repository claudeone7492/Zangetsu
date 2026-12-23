import 'package:flutter_test/flutter_test.dart';
import 'package:watch_app/core/models/media_item.dart';
import 'package:watch_app/core/models/provider_info.dart';
import 'package:watch_app/core/share/share_link.dart';

void main() {
  group('ShareLink.watchUrl', () {
    test('builds the https open link for the Discord button', () {
      final url = ShareLink.watchUrl(
        sourceId: 'cs:hiAnime',
        url: 'https://hianime.to/watch/one-piece-100',
        title: 'One Piece',
        type: ProviderType.anime,
      );
      expect(url, startsWith('https://edgesenterprise.com/open/'));
      expect(url, contains('s=cs%3AhiAnime'));
      expect(url, contains('One+Piece'));
    });

    test('null when the title identity is incomplete', () {
      expect(
        ShareLink.watchUrl(
          sourceId: '',
          url: 'https://hianime.to/watch/x',
          title: 'X',
          type: ProviderType.anime,
        ),
        isNull,
      );
      expect(
        ShareLink.watchUrl(
          sourceId: 'cs:hiAnime',
          url: null,
          title: 'X',
          type: ProviderType.anime,
        ),
        isNull,
      );
      expect(
        ShareLink.watchUrl(
          sourceId: 'cs:hiAnime',
          url: '',
          title: 'X',
          type: ProviderType.anime,
        ),
        isNull,
      );
    });
  });

  group('ShareLink referral', () {
    MediaItem item() => const MediaItem(
      id: 'https://hianime.to/watch/one-piece-100',
      title: 'One Piece',
      url: 'https://hianime.to/watch/one-piece-100',
      type: ProviderType.anime,
      sourceId: 'cs:hiAnime',
    );

    test('carries the sharer code as r, next to the cover in c', () {
      final link = Uri.parse(
        ShareLink.forItem(item(), referral: 'zang-abc123'),
      );
      expect(link.queryParameters['r'], 'ZANGABC123');
      expect(link.host, 'edgesenterprise.com');
      expect(link.path, '/open/');
    });

    test('no code means no parameter at all', () {
      expect(
        Uri.parse(ShareLink.forItem(item())).queryParameters.containsKey('r'),
        isFalse,
      );
      expect(
        Uri.parse(
          ShareLink.forItem(item(), referral: 'no'),
        ).queryParameters.containsKey('r'),
        isFalse,
      );
    });

    test('shareText shows the title above the link', () {
      final text = ShareLink.shareText(item(), referral: 'ZANGABC123');
      expect(text, startsWith('One Piece\n\nWatch on Zangetsu:\nhttps://'));
      expect(text, contains('r=ZANGABC123'));
    });

    test('referralOf reads the code back off a deep link', () {
      expect(
        ShareLink.referralOf(
          Uri.parse('zangetsu://open?s=cs:hiAnime&u=https://x/y&r=ZANGABC123'),
        ),
        'ZANGABC123',
      );
      expect(
        ShareLink.referralOf(
          Uri.parse('zangetsu://open?s=cs:hiAnime&u=https://x/y'),
        ),
        isNull,
      );
      expect(
        ShareLink.referralOf(
          Uri.parse('https://edgesenterprise.com/open?r=ZANGABC123'),
        ),
        isNull,
      );
    });

    test('the deep link still parses into the item with the code present', () {
      final deep = Uri.parse(
        'zangetsu://open?s=cs:hiAnime&u=https://x/y&t=One+Piece&y=a&r=ZANGABC123',
      );
      final parsed = ShareLink.parse(deep);
      expect(parsed?.sourceId, 'cs:hiAnime');
      expect(parsed?.title, 'One Piece');
      expect(ShareLink.referralOf(deep), 'ZANGABC123');
    });
  });
}
