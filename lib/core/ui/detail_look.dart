import 'package:flutter/foundation.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../hive/safe_box.dart';

/// How a title page is drawn.
///
/// The words are the same either way — title, meta, play, episodes, sources —
/// so this is a look, not a second page. It lives in `ui_prefs` beside the
/// header height because both are the same question: how much room the
/// artwork gets before the words start.
enum DetailPage {
  /// The artwork sits in a banner and the words begin under it.
  fresh('new', 'New'),

  /// The artwork runs behind the whole first screen and the words sit at its
  /// foot, over it.
  classic('old', 'Old');

  const DetailPage(this.id, this.label);

  /// Stored as upstream stores it, so a carried-over settings file keeps its
  /// choice.
  final String id;
  final String label;

  static DetailPage byId(String? id) =>
      values.firstWhere((p) => p.id == id, orElse: () => DetailPage.fresh);
}

class DetailLook {
  const DetailLook._();

  static const String boxName = 'ui_prefs';
  static const String _key = 'detailPage';

  /// Bumped on change so an open title page redraws.
  static final ValueNotifier<int> revision = ValueNotifier<int>(0);

  static DetailPage _page = DetailPage.fresh;

  static DetailPage get page => _page;

  static bool get classic => _page == DetailPage.classic;

  /// How tall the artwork runs for a screen [screen] tall.
  ///
  /// The new page's banner is a fixed 320 before the header-height preference;
  /// the classic page takes most of the first screen, because the words are
  /// drawn over its foot rather than under it.
  static double heroHeight({
    required double screen,
    required double headerFactor,
    double banner = 320,
  }) {
    final base = classic ? (screen * 0.62).clamp(360.0, 620.0) : banner;
    return base * headerFactor;
  }

  static Future<void> load() async {
    if (!Hive.isBoxOpen(boxName)) await openBoxSafely<dynamic>(boxName);
    if (!Hive.isBoxOpen(boxName)) return;
    final raw = Hive.box<dynamic>(boxName).get(_key);
    _page = DetailPage.byId(raw is String ? raw : null);
  }

  static Future<void> set(DetailPage page) async {
    _page = page;
    revision.value++;
    if (!Hive.isBoxOpen(boxName)) await openBoxSafely<dynamic>(boxName);
    if (!Hive.isBoxOpen(boxName)) return;
    await Hive.box<dynamic>(boxName).put(_key, page.id);
  }
}
