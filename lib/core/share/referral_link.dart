import '../environment.dart';

/// Builds and reads the referral invite links the Share button hands out.
///
/// The shareable form is the HTTPS page in [Environment.referralJoinUrl],
/// because a link has to survive being pasted into a chat app. That page offers
/// the download and then hands the same code back as
/// `zangetsu://referral?code=…`, which [OpenLinkService] applies. Both forms
/// are parsed here so an install that already carries a verified App Link (or
/// a browser that opens the scheme directly) lands on the same code path.
class ReferralLink {
  const ReferralLink._();

  /// Anything outside this shape is treated as "not a code" and dropped before
  /// it reaches the server. Deliberately looser than the current `ZANG` + 6
  /// format: the server is the authority on what exists, and pinning the exact
  /// length here would mean shipping an app update to change it.
  static final RegExp _codeShape = RegExp(r'^[A-Z0-9]{4,24}$');

  /// The invite URL for [code], carrying the readable `ZANG-XXXXXX` form —
  /// it is also what the recipient reads off the page if the hand-off fails.
  static String joinUrl(String code) {
    final clean = normalize(code);
    if (clean == null) throw ArgumentError.value(code, 'code', 'not a code');
    return Uri.parse(
      Environment.referralJoinUrl,
    ).replace(queryParameters: {'c': pretty(clean)}).toString();
  }

  /// The deeplink the invite page uses to hand the code to an installed app.
  static String deepLink(String code) {
    final clean = normalize(code);
    if (clean == null) throw ArgumentError.value(code, 'code', 'not a code');
    return Uri(
      scheme: Environment.trackerRedirectScheme,
      host: Environment.referralLinkHost,
      queryParameters: {'code': clean},
    ).toString();
  }

  /// `ZANGABC123` from `zang-abc123`, or null when [raw] is not a code at all.
  static String? normalize(String? raw) {
    if (raw == null) return null;
    final clean = raw.replaceAll(RegExp(r'[^A-Za-z0-9]'), '').toUpperCase();
    return _codeShape.hasMatch(clean) ? clean : null;
  }

  /// The `ZANG-XXXXXX` form shown to a person.
  static String pretty(String code) {
    final clean = normalize(code);
    if (clean == null) return code.trim().toUpperCase();
    return clean.length > 4
        ? '${clean.substring(0, 4)}-${clean.substring(4)}'
        : clean;
  }

  /// The code carried by a `zangetsu://referral` deeplink or the HTTPS invite
  /// page, or null when [uri] is neither.
  static String? parse(Uri uri) {
    if (!_isInviteUri(uri)) return null;
    final q = uri.queryParameters;
    return normalize(q['code'] ?? q['c']);
  }

  static bool _isInviteUri(Uri uri) {
    if (uri.scheme == Environment.trackerRedirectScheme &&
        uri.host == Environment.referralLinkHost) {
      return true;
    }
    if (uri.scheme != 'http' && uri.scheme != 'https') return false;
    final site = Uri.parse(Environment.referralJoinUrl);
    final host = uri.host.replaceFirst(RegExp(r'^www\.'), '');
    if (host != site.host) return false;
    final path = uri.path.replaceAll(RegExp(r'/+$'), '');
    final sitePath = site.path.replaceAll(RegExp(r'/+$'), '');
    return path == sitePath;
  }
}
