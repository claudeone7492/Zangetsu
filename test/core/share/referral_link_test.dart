import 'package:flutter_test/flutter_test.dart';
import 'package:watch_app/core/environment.dart';
import 'package:watch_app/core/share/referral_link.dart';

void main() {
  final site = Uri.parse(Environment.referralJoinUrl);

  test('joinUrl is the HTTPS invite page with the readable code', () {
    final uri = Uri.parse(ReferralLink.joinUrl('zang-abc123'));

    expect(uri.scheme, 'https');
    expect(uri.host, site.host);
    expect(uri.path, '/join');
    expect(uri.queryParameters['c'], 'ZANG-ABC123');
  });

  test('deepLink carries the bare code for the app to redeem', () {
    final uri = Uri.parse(ReferralLink.deepLink('ZANG-ABC123'));

    expect(uri.scheme, Environment.trackerRedirectScheme);
    expect(uri.host, Environment.referralLinkHost);
    expect(uri.queryParameters['code'], 'ZANGABC123');
  });

  test('parse round-trips both forms of the link', () {
    expect(
      ReferralLink.parse(Uri.parse(ReferralLink.joinUrl('ZANGABC123'))),
      'ZANGABC123',
    );
    expect(
      ReferralLink.parse(Uri.parse(ReferralLink.deepLink('ZANGABC123'))),
      'ZANGABC123',
    );
  });

  test('parse tolerates a www host, a trailing slash and the long param', () {
    expect(
      ReferralLink.parse(
        Uri.parse('https://www.${site.host}${site.path}/?code=ZANGABC123'),
      ),
      'ZANGABC123',
    );
  });

  test('normalize keeps the code and drops everything else', () {
    expect(ReferralLink.normalize(' zang abc-123 '), 'ZANGABC123');
    expect(ReferralLink.normalize(null), isNull);
    expect(ReferralLink.normalize(''), isNull);
    expect(ReferralLink.normalize('ab'), isNull);
    expect(ReferralLink.normalize('!!'), isNull);
  });

  test('pretty is the ZANG-XXXXXX form people read off the page', () {
    expect(ReferralLink.pretty('zangabc123'), 'ZANG-ABC123');
    expect(ReferralLink.pretty('AB'), 'AB');
  });

  test('parse ignores links that are not invites', () {
    // Another zangetsu:// host, another site's /join, and the page with no code.
    expect(ReferralLink.parse(Uri.parse('zangetsu://open?url=x')), isNull);
    expect(
      ReferralLink.parse(Uri.parse('${Environment.siteBaseUrl}/join?c=ZANGABC123')),
      isNull,
    );
    expect(ReferralLink.parse(Uri.parse('${site.toString()}?c=!!')), isNull);
  });

  test('joinUrl refuses a value that is not a code', () {
    expect(() => ReferralLink.joinUrl('!!'), throwsArgumentError);
  });
}
