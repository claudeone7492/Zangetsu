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
    });

    test('the https page link carries the code too', () {
      // App Links delivers the page URL itself, not the custom scheme, so the
      // code has to be readable from that shape as well.
      expect(
        ShareLink.referralOf(
          Uri.parse('https://edgesenterprise.com/open/?r=ZANGABC123'),
        ),
        'ZANGABC123',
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

  group('ShareLink.parse on the https page link', () {
    test('the share URL itself parses into the item', () {
      final item = MediaItem(
        id: 'https://hianime.to/watch/one-piece-100',
        title: 'One Piece',
        url: 'https://hianime.to/watch/one-piece-100',
        type: ProviderType.movie,
        sourceId: 'cs:hiAnime',
        cover: 'https://cdn.example/cover.jpg',
        savedFrom: 'hianime',
      );
      final shared = Uri.parse(ShareLink.forItem(item, referral: 'ZANG-ABC123'));
      // Exactly what Android hands the app once the domain is verified — the
      // browser (and its blocked custom-scheme launch) never runs.
      expect(shared.scheme, 'https');
      final parsed = ShareLink.parse(shared);
      expect(parsed?.sourceId, 'cs:hiAnime');
      expect(parsed?.title, 'One Piece');
      expect(parsed?.url, item.url);
      expect(parsed?.cover, item.cover);
      expect(parsed?.savedFrom, 'hianime');
      expect(parsed?.type, ProviderType.movie);
      expect(ShareLink.referralOf(shared), 'ZANGABC123');
    });

    test('a page without its trailing slash is the same link', () {
      final parsed = ShareLink.parse(
        Uri.parse('https://edgesenterprise.com/open?s=cs:hiAnime&u=https://x/y'),
      );
      expect(parsed?.sourceId, 'cs:hiAnime');
    });

    test('the old domain still parses', () {
      final parsed = ShareLink.parse(
        Uri.parse(
          'https://zangetsu.online/open/?s=cs:hiAnime&u=https://x/y&t=One+Piece',
        ),
      );
      expect(parsed?.title, 'One Piece');
    });

    test('other pages on the same host are not share links', () {
      for (final url in [
        'https://edgesenterprise.com/join?c=ZANGABC123',
        'https://edgesenterprise.com/',
        'https://example.com/open/?s=cs:hiAnime&u=https://x/y',
      ]) {
        expect(ShareLink.parse(Uri.parse(url)), isNull, reason: url);
        expect(ShareLink.referralOf(Uri.parse(url)), isNull, reason: url);
      }
    });
  });
}
