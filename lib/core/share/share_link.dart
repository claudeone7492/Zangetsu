import '../environment.dart';
import '../models/media_item.dart';
import '../models/provider_info.dart';
import 'referral_link.dart';

/// Encodes a [MediaItem] into a short shareable web link and decodes an incoming
/// link — `zangetsu://open?…` or the page's own `https://…/open/?…` — back into
/// a [MediaItem].
///
/// The shared link is an HTTPS URL to the site's `/open/` page:
///   `https://…/Zangetsu-Site/open/?s=<source>&u=<url>&t=<title>&y=<a|m>&c=<cover>`
/// Only the fields needed to re-open the title are carried — the Detail
/// re-fetches everything else — which keeps the link short. When installed, the
/// app catches it via `zangetsu://open?…`; otherwise the page offers the app.
class ShareLink {
  const ShareLink._();

  /// The short web link to share for [item].
  ///
  /// [referral] is the sharer's own code; it rides along as `r` so the person
  /// who taps the link is credited to whoever sent it, whether they install
  /// from it or already have the app.
  static String forItem(MediaItem item, {String? referral}) {
    final code = ReferralLink.normalize(referral);
    final cover = item.cover;
    return Uri.parse(Environment.siteOpenUrl)
        .replace(
          queryParameters: {
            's': item.sourceId,
            'u': item.url,
            't': item.title,
            'y': item.type == ProviderType.movie ? 'm' : 'a',
            // Carried so an opened link has art straight away. Detail otherwise has
            // nothing to draw until the source's own detail call returns, and for a
            // source that omits the cover there it never appears at all.
            // Only the URL: covers needing a Referer are a minority and would bloat
            // every link with headers to rescue them.
            if (cover != null && cover.isNotEmpty) 'c': cover,
            // The catalogue you were looking at, so the person opening it sees the
            // same page rather than their own provider's version of the title.
            // Absent on links from older builds, and on source titles, which carry
            // their source in `s` already.
            if (item.savedFrom != null && item.savedFrom!.isNotEmpty)
              'p': item.savedFrom!,
            'r': ?code,
          },
        )
        .toString();
  }

  /// Human-facing share text: the title + the link.
  static String shareText(MediaItem item, {String? referral}) =>
      '${item.title}\n\nWatch on Zangetsu:\n'
      '${forItem(item, referral: referral)}';

  /// "Open in Zangetsu" URL for the Discord Rich Presence button while
  /// watching: the same https share link, so a friend with the app lands on
  /// this exact title and one without gets the install page. Null when the
  /// title identity is incomplete (no source or url to reopen).
  static String? watchUrl({
    required String sourceId,
    required String? url,
    required String title,
    required ProviderType type,
    String? cover,
    String? savedFrom,
  }) {
    if (sourceId.isEmpty || url == null || url.isEmpty) return null;
    return forItem(
      MediaItem(
        id: url,
        title: title,
        url: url,
        type: type,
        sourceId: sourceId,
        cover: (cover != null && cover.isNotEmpty) ? cover : null,
        savedFrom: savedFrom,
      ),
    );
  }

  /// The referral code an open link carried, or null. Kept apart from [parse]
  /// because the item is what the screen needs and the code is a side effect
  /// the caller may not be able to act on.
  static String? referralOf(Uri uri) {
    if (!isOpenUri(uri)) return null;
    return ReferralLink.normalize(uri.queryParameters['r']);
  }

  /// Whether [uri] carries a shared title.
  ///
  /// Two shapes, same payload: the site page (`https://…/open/?s=…`, what App
  /// Links delivers when Android has verified the domain — no browser at all)
  /// and the custom scheme the page fires when it has not
  /// (`zangetsu://open?s=…`).
  static bool isOpenUri(Uri uri) {
    if (uri.scheme == Environment.openLinkScheme &&
        uri.host == Environment.openLinkHost) {
      return true;
    }
    if (uri.scheme != 'http' && uri.scheme != 'https') return false;
    for (final site in Environment.openLinkSites) {
      final page = Uri.parse(site);
      if (uri.host == page.host && _trimPath(uri.path) == _trimPath(page.path)) {
        return true;
      }
    }
    return false;
  }

  static String _trimPath(String path) => path.replaceAll(RegExp(r'/+$'), '');

  /// Parse a `zangetsu://open?s=…&u=…` deep link into a [MediaItem], or null
  /// when [uri] is not an open-link or is missing the source/url.
  static MediaItem? parse(Uri uri) {
    if (!isOpenUri(uri)) return null;
    final q = uri.queryParameters;
    final s = q['s'], u = q['u'];
    if (s == null || s.isEmpty || u == null || u.isEmpty) return null;
    final c = q['c'];
    return MediaItem(
      id: u, // stable key; the source addresses the title by url anyway
      title: q['t'] ?? '',
      url: u,
      type: q['y'] == 'm' ? ProviderType.movie : ProviderType.anime,
      sourceId: s,
      // Absent on links shared by older builds, which is why Detail still
      // falls back to whatever the source's detail call returns.
      cover: (c != null && c.isNotEmpty) ? c : null,
      // Null on an older link: the recipient then reads it with their own
      // provider, which is what happened before this was carried at all.
      savedFrom: q['p'],
    );
  }
}
