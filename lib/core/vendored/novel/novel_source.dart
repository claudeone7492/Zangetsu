import 'package:flutter/foundation.dart';

/// One novel source. Ported from VyseTV's `novel_plugins.dart` so the EPUB
/// reader and the book model do not depend on the LNReader plugin bridge
/// (that bridge maps onto Zangetsu's `JsPackManager` in a later step).
@immutable
class NovelSource {
  const NovelSource({
    required this.repoUrl,
    required this.pluginId,
    required this.name,
    this.lang = '',
    this.site = '',
    this.iconUrl = '',
    this.version = '',
  });

  final String repoUrl;
  final String pluginId;
  final String name;
  final String lang;
  final String site;
  final String iconUrl;
  final String version;

  String get repoKey => _repoKey(repoUrl);
  String get key => '$repoKey:$pluginId';

  String novelId(String novelPath) => 'nl:$repoKey:$pluginId:$novelPath';

  /// Stable short handle for a repository URL (FNV-1a, hex).
  static String _repoKey(String url) {
    var h = 2166136261;
    for (final b in url.codeUnits) {
      h = ((h ^ b) * 16777619) & 0x7FFFFFFF;
    }
    return h.toRadixString(16);
  }

  @override
  bool operator ==(Object other) =>
      other is NovelSource &&
      other.repoUrl == repoUrl &&
      other.pluginId == pluginId;

  @override
  int get hashCode => Object.hash(repoUrl, pluginId);
}
