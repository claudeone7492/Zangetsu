import 'package:flutter/foundation.dart' show debugPrint;

import 'stream_relay.dart';

/// The app's entry point to the local stream relay, which serves streams from
/// 127.0.0.1 so the player can open things it could not open directly:
///
/// * DASH (`.mpd`) — converted to an HLS playlist of the same segments;
/// * header-locked hosts — each piece is re-fetched with the headers the
///   source asked for (a Referer/Origin the CDN checks).
///
/// Narrow on purpose: only DASH is routed through it today, because everything
/// else the app already plays better on the direct URL. Any failure returns
/// null and the caller keeps the original URL, so this can never be the reason
/// a stream stops working.
class StreamRelay {
  StreamRelay._();

  /// A loopback URL for [url], or null when the relay has nothing to add (or
  /// failed). [headers] are the ones the source's host insists on.
  static Future<String?> wrapIfNeeded(
    String url, {
    Map<String, String>? headers,
    double? from,
  }) async {
    final uri = Uri.tryParse(url);
    if (uri == null || !uri.hasScheme) return null;
    if (uri.scheme != 'http' && uri.scheme != 'https') return null;
    if (!isDashUrl(url)) return null;
    try {
      if (headers != null && headers.isNotEmpty) {
        StreamProxy.instance.useHeaders(url, headers);
      }
      final wrapped = await StreamProxy.instance.wrap(url, from: from);
      debugPrint('[relay] DASH → ${wrapped.replaceAll(_keyFile, '…')}');
      return wrapped;
    } catch (e) {
      debugPrint('[relay] could not wrap $url: $e');
      return null;
    }
  }

  /// A DASH manifest, by extension or by what the URL says it is.
  static bool isDashUrl(String url) {
    final path = Uri.tryParse(url)?.path.toLowerCase() ?? url.toLowerCase();
    return path.endsWith('.mpd') || url.toLowerCase().contains('.mpd?');
  }

  static final _keyFile = RegExp(r'/[A-Za-z0-9_-]{20,}/');
}
