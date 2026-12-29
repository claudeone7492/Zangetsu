import 'dart:convert';
import 'dart:typed_data';

/// Which protocol a Telegram proxy speaks.
enum TgProxyKind { mtproto, socks5 }

/// A proxy Telegram can be reached through: an MTProxy, or a SOCKS5 server.
///
/// Ported from VyseTV's `TgProxy`. What is kept is the part that matters on a
/// network that blocks Telegram: the link shapes the app accepts, the label it
/// shows (never the secret), and the round trip back to the link it was parsed
/// from, which is what the preferences store.
class TgProxy {
  const TgProxy.mtproto({
    required this.host,
    required this.port,
    required String this.secret,
  }) : kind = TgProxyKind.mtproto,
       user = null,
       pass = null;

  const TgProxy.socks5({
    required this.host,
    required this.port,
    this.user,
    this.pass,
  }) : kind = TgProxyKind.socks5,
       secret = null;

  final TgProxyKind kind;
  final String host;
  final int port;

  /// An MTProxy's secret: hex (`dd…`, `ee…` with the disguise's site) or
  /// base64.
  final String? secret;
  final String? user;
  final String? pass;

  /// How settings shows it, without the secret or the password.
  String get label =>
      '${kind == TgProxyKind.mtproto ? 'MTProxy' : 'SOCKS5'} · $host:$port';

  /// The link it came from, in Telegram's own shape: what is saved.
  String get link => kind == TgProxyKind.mtproto
      ? 'tg://proxy?server=${Uri.encodeQueryComponent(host)}'
            '&port=$port&secret=${Uri.encodeQueryComponent(secret!)}'
      : 'tg://socks?server=${Uri.encodeQueryComponent(host)}&port=$port'
            '${user == null ? '' : '&user=${Uri.encodeQueryComponent(user!)}'}'
            '${pass == null ? '' : '&pass=${Uri.encodeQueryComponent(pass!)}'}';

  /// The secret as bytes: hex, or base64 (url-safe or not). Null when it is
  /// neither.
  Uint8List? get secretBytes => secret == null ? null : tgSecretBytes(secret!);

  /// Null for anything that is not a proxy link: `tg://proxy?…`,
  /// `https://t.me/proxy?…`, `tg://socks?…`, `https://t.me/socks?…` or
  /// `socks5://[user:pass@]host:port`.
  static TgProxy? parse(String text) {
    final t = text.trim();
    if (t.isEmpty || t.contains(RegExp(r'\s'))) return null;
    final uri = Uri.tryParse(t);
    if (uri == null) return null;
    final scheme = uri.scheme.toLowerCase();
    if (scheme == 'socks5' || scheme == 'socks5h') {
      if (uri.host.isEmpty || !uri.hasPort || uri.port <= 0) return null;
      final info = uri.userInfo;
      final at = info.indexOf(':');
      return TgProxy.socks5(
        host: uri.host,
        port: uri.port,
        user: info.isEmpty
            ? null
            : Uri.decodeComponent(at < 0 ? info : info.substring(0, at)),
        pass: at < 0 ? null : Uri.decodeComponent(info.substring(at + 1)),
      );
    }
    String? what;
    if (scheme == 'tg') {
      what = uri.host.toLowerCase();
    } else if (scheme == 'http' || scheme == 'https') {
      final host = uri.host.toLowerCase().replaceFirst(RegExp(r'^www\.'), '');
      if (host != 't.me' && host != 'telegram.me' && host != 'telegram.dog') {
        return null;
      }
      final segments = uri.pathSegments.where((p) => p.isNotEmpty);
      what = segments.isEmpty ? null : segments.first.toLowerCase();
    }
    final q = uri.queryParameters;
    final server = (q['server'] ?? '').trim();
    final port = int.tryParse(q['port'] ?? '') ?? 0;
    if (server.isEmpty || port <= 0 || port > 65535) return null;
    if (what == 'proxy') {
      final secret = (q['secret'] ?? '').trim();
      if (tgSecretBytes(secret) == null) return null;
      return TgProxy.mtproto(host: server, port: port, secret: secret);
    }
    if (what == 'socks') {
      final user = q['user'];
      final pass = q['pass'];
      return TgProxy.socks5(
        host: server,
        port: port,
        user: user == null || user.isEmpty ? null : user,
        pass: pass == null || pass.isEmpty ? null : pass,
      );
    }
    return null;
  }

  /// The saved link back as a proxy, or null when nothing usable was saved.
  static TgProxy? fromLink(String? link) {
    final value = link?.trim() ?? '';
    return value.isEmpty ? null : parse(value);
  }
}

/// An MTProxy secret as bytes: 32 hex digits, `dd` + 32, `ee` + 32 + the
/// disguise's site in hex, or the same in base64. Null when it is none of
/// those.
Uint8List? tgSecretBytes(String secret) {
  final s = secret.trim();
  if (RegExp(r'^[0-9a-fA-F]+$').hasMatch(s) && s.length.isEven && s.length >= 32) {
    final out = Uint8List(s.length ~/ 2);
    for (var i = 0; i < out.length; i++) {
      out[i] = int.parse(s.substring(i * 2, i * 2 + 2), radix: 16);
    }
    return _secretShape(out) ? out : null;
  }
  try {
    final norm = s.replaceAll('-', '+').replaceAll('_', '/');
    final bytes = base64.decode(norm.padRight((norm.length + 3) ~/ 4 * 4, '='));
    return _secretShape(bytes) ? bytes : null;
  } catch (_) {
    return null;
  }
}

bool _secretShape(Uint8List b) {
  if (b.length == 16) return true;
  if (b.length == 17 && b[0] == 0xdd) return true;
  return b.length > 17 && b[0] == 0xee;
}
