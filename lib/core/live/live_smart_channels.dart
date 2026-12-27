import 'package:flutter/foundation.dart';
import 'package:hive/hive.dart';

import '../hive/safe_box.dart';
import '../models/media_item.dart';

/// A saved keyword filter that gathers channels from every playlist into one
/// rail — "Football", "News AR", "Kids".
///
/// The playlist already says what each channel is called, so a rule is only
/// words: a channel joins the rail when its name contains any of them. That
/// keeps a rail useful across a bundled catalogue and three imported playlists
/// whose group names agree about nothing.
@immutable
class SmartChannelRule {
  const SmartChannelRule({
    required this.id,
    required this.label,
    required this.keywords,
  });

  final String id;
  final String label;
  final List<String> keywords;

  /// Whether [name] belongs in this rail. Case- and spacing-insensitive, and a
  /// keyword matches anywhere in the name, because channel names carry their
  /// qualifiers after the part people say ("beIN SPORTS 2 AR HD").
  bool matches(String name) {
    final haystack = _squash(name);
    if (haystack.isEmpty) return false;
    return keywords.any((k) {
      final needle = _squash(k);
      return needle.isNotEmpty && haystack.contains(needle);
    });
  }

  static String _squash(String s) =>
      s.toLowerCase().replaceAll(RegExp(r'\s+'), ' ').trim();

  Map<String, Object?> toMap() => {
    'id': id,
    'label': label,
    'keywords': keywords,
  };

  static SmartChannelRule? fromMap(Object? raw) {
    if (raw is! Map) return null;
    final id = raw['id']?.toString() ?? '';
    final label = raw['label']?.toString() ?? '';
    final keywords = [
      for (final k in (raw['keywords'] is List ? raw['keywords'] as List : []))
        if (k.toString().trim().isNotEmpty) k.toString().trim(),
    ];
    if (id.isEmpty || label.isEmpty || keywords.isEmpty) return null;
    return SmartChannelRule(id: id, label: label, keywords: keywords);
  }

  @override
  bool operator ==(Object other) =>
      other is SmartChannelRule &&
      other.id == id &&
      other.label == label &&
      listEquals(other.keywords, keywords);

  @override
  int get hashCode => Object.hash(id, label, Object.hashAll(keywords));
}

/// The user's smart channels, kept as rules rather than as copies of channels:
/// a playlist edited tomorrow still feeds the rail.
class LiveSmartChannels {
  const LiveSmartChannels._();

  static const String boxName = 'live_smart_channels';

  /// Read by the Live TV screen; a rule added in Manage shows up as a pill
  /// without reloading anything.
  static final ValueNotifier<List<SmartChannelRule>> rules = ValueNotifier(
    const [],
  );

  static Future<void> init() async {
    if (!Hive.isBoxOpen(boxName)) await openBoxSafely(boxName);
    await load();
  }

  static Future<void> load() async {
    final box = Hive.isBoxOpen(boxName) ? Hive.box(boxName) : null;
    if (box == null) {
      rules.value = const [];
      return;
    }
    final out = <SmartChannelRule>[];
    for (final raw in box.values) {
      final rule = SmartChannelRule.fromMap(raw);
      if (rule != null) out.add(rule);
    }
    out.sort((a, b) => a.label.toLowerCase().compareTo(b.label.toLowerCase()));
    rules.value = List.unmodifiable(out);
  }

  /// Saves a rule. Returned rather than thrown away so the caller can select
  /// the pill it just made.
  static Future<SmartChannelRule> add(String label, String keywords) async {
    final words = [
      for (final w in keywords.split(','))
        if (w.trim().isNotEmpty) w.trim(),
    ];
    final rule = SmartChannelRule(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      label: label.trim(),
      keywords: words,
    );
    final box = Hive.isBoxOpen(boxName) ? Hive.box(boxName) : null;
    await box?.put(rule.id, rule.toMap());
    await load();
    return rule;
  }

  static Future<void> remove(String id) async {
    final box = Hive.isBoxOpen(boxName) ? Hive.box(boxName) : null;
    await box?.delete(id);
    await load();
  }

  /// The channels [rule] gathers from [channels], in the order they were given
  /// and without repeats — a channel that appears in two playlists is one row.
  static List<MediaItem> filter(
    List<MediaItem> channels,
    SmartChannelRule rule,
  ) {
    final seen = <String>{};
    return [
      for (final c in channels)
        if (rule.matches(c.title) && seen.add(c.url)) c,
    ];
  }

  /// Every rail at once, for counting rules in the Manage screen.
  static Map<String, List<MediaItem>> collect(
    List<MediaItem> channels,
    List<SmartChannelRule> all,
  ) => {for (final r in all) r.id: filter(channels, r)};
}
