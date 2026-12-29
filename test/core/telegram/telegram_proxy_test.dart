import 'package:flutter_test/flutter_test.dart';
import 'package:watch_app/core/telegram/telegram_proxy.dart';

void main() {
  group('TgProxy.parse', () {
    test('reads an MTProxy link', () {
      final proxy = TgProxy.parse(
        'tg://proxy?server=proxy.example&port=443&secret='
        'dd0123456789abcdef0123456789abcdef',
      );
      expect(proxy, isNotNull);
      expect(proxy!.kind, TgProxyKind.mtproto);
      expect(proxy.host, 'proxy.example');
      expect(proxy.port, 443);
      expect(proxy.secret, 'dd0123456789abcdef0123456789abcdef');
      expect(proxy.secretBytes, hasLength(17));
      expect(proxy.label, 'MTProxy · proxy.example:443');
      expect(proxy.label, isNot(contains('0123456789')));
    });

    test('reads the t.me proxy page and socks links', () {
      expect(
        TgProxy.parse(
          'https://t.me/proxy?server=p.example&port=8443&secret='
          '0123456789abcdef0123456789abcdef',
        )?.host,
        'p.example',
      );
      final socks = TgProxy.parse('tg://socks?server=s.example&port=1080&user=u&pass=p');
      expect(socks?.kind, TgProxyKind.socks5);
      expect(socks?.user, 'u');
      expect(socks?.pass, 'p');
    });

    test('reads a socks5:// URL, with credentials', () {
      final proxy = TgProxy.parse('socks5://me:secret@s.example:1080');
      expect(proxy?.host, 's.example');
      expect(proxy?.port, 1080);
      expect(proxy?.user, 'me');
      expect(proxy?.pass, 'secret');
      expect(proxy?.label, 'SOCKS5 · s.example:1080');
    });

    test('rejects what is not a proxy link', () {
      for (final text in [
        '',
        'just words',
        'tg://proxy?server=x.example&port=443',
        'tg://proxy?server=x.example&port=99999&secret=0123456789abcdef0123456789abcdef',
        'tg://proxy?server=x.example&port=443&secret=nope',
        'https://example.com/proxy?server=x&port=443&secret=0123456789abcdef0123456789abcdef',
        'socks5://s.example',
      ]) {
        expect(TgProxy.parse(text), isNull, reason: text);
      }
    });
  });

  test('link round-trips through parse', () {
    for (final link in [
      'tg://proxy?server=p.example&port=443&secret=0123456789abcdef0123456789abcdef',
      'tg://socks?server=s.example&port=1080&user=u&pass=p',
    ]) {
      final proxy = TgProxy.parse(link)!;
      expect(TgProxy.parse(proxy.link)?.label, proxy.label);
    }
  });

  test('a saved link comes back as a proxy, an empty one as null', () {
    expect(TgProxy.fromLink(''), isNull);
    expect(TgProxy.fromLink(null), isNull);
    expect(TgProxy.fromLink('garbage'), isNull);
    expect(
      TgProxy.fromLink(
        'tg://proxy?server=p.example&port=443&secret=0123456789abcdef0123456789abcdef',
      )?.port,
      443,
    );
  });
}
