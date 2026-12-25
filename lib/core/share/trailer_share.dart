import 'package:share_plus/share_plus.dart';

import '../models/media_item.dart';
import 'share_link.dart';

/// The trailer player's share payload.
///
/// Deliberately different from the Detail pill's share ([ShareLink.shareText]
/// alone): the trailer is sent as a file so the recipient can watch it without
/// opening anything, with the pill's exact link as the caption so the title is
/// still one tap away. A missing file degrades to the link rather than to
/// nothing.
ShareParams trailerShareParams({
  required MediaItem item,
  String? path,
  String? referral,
}) {
  final text = ShareLink.shareText(item, referral: referral);
  if (path == null || path.isEmpty) return ShareParams(text: text);
  return ShareParams(files: [XFile(path)], text: text);
}
