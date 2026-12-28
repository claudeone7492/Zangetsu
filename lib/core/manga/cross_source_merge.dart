// One title across several sites.
//
// A manga usually runs on more than one site. This groups the same title from
// different sources and keeps the links the reader is on, so a chapter missing
// on one site can be read on another without searching again.
//
// Ported from VyseTV 1.1.8 (`data/merge/cross_source_merge.dart`): the title
// normalisation, the grouping and the rule for finding the chapter you were on
// in another site's numbering are the same. Upstream synced the links to the
// account; here they stay on the device, in the `manga_merged` box.

import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart' show ValueNotifier, immutable;
import 'package:hive/hive.dart';

import '../models/episode.dart';
import '../models/media_item.dart';
import '../models/provider_info.dart';

/// A title's name reduced to what two sites agree on: edition and format tags,
/// punctuation, a leading "the" and spacing all go, so "The 100 Girlfriends
/// Who Really, Really, Really, Really, Really Love You (Official)" meets
/// "100 Girlfriends Who Really Really Really Really Really Love You".
String normalizeTitleKey(String raw) {
  var s = raw.toLowerCase().trim();
  if (s.isEmpty) return '';
  s = s.replaceAll(RegExp(r'\([^)]*\)|\[[^\]]*\]|\{[^}]*\}'), ' ');
  s = s.replaceAll(
    RegExp(r'\b(light novel|web novel|wn|ln|novel|manga|manhwa|manhua|official)\b'),
    ' ',
  );
  s = s.replaceAll(RegExp(r'[^a-z0-9]+'), '');
  if (s.startsWith('the') && s.length > 5) s = s.substring(3);
  return s;
}

/// Whether [a] and [b] name the same title.
bool titlesMatch(String a, String b) {
  final na = normalizeTitleKey(a);
  return na.length >= 2 && na == normalizeTitleKey(b);
}

/// One title, with the same title from other sources beside it.
@immutable
class MergedGroup<T> {
  const MergedGroup({
    required this.key,
    required this.primary,
    this.alternates = const [],
  });

  final String key;
  final T primary;
  final List<T> alternates;

  int get sourceCount => 1 + alternates.length;
  List<T> get all => [primary, ...alternates];
}

/// Groups [items] by [normalizeTitleKey], one item per source in a group, and
/// puts the one with a cover first. Items with no title group by id alone.
List<MergedGroup<T>> mergeByTitle<T>({
  required Iterable<T> items,
  required String Function(T item) titleOf,
  required String Function(T item) idOf,
  required String Function(T item) coverOf,
  String Function(T item)? sourceKeyOf,
}) {
  final seenIds = <String>{};
  final buckets = <String, List<T>>{};
  final order = <String>[];

  for (final item in items) {
    final id = idOf(item);
    if (id.isEmpty || !seenIds.add(id)) continue;
    final norm = normalizeTitleKey(titleOf(item));
    final key = norm.isEmpty ? 'id:$id' : norm;
    final list = buckets.putIfAbsent(key, () {
      order.add(key);
      return <T>[];
    });
    final src = sourceKeyOf?.call(item);
    if (src == null || !list.any((e) => sourceKeyOf?.call(e) == src)) {
      list.add(item);
    }
  }

  return [
    for (final key in order)
      if (buckets[key] case final list?) _groupOf(key, list, coverOf),
  ];
}

MergedGroup<T> _groupOf<T>(
  String key,
  List<T> list,
  String Function(T item) coverOf,
) {
  var primaryIdx = list.indexWhere((e) => coverOf(e).trim().isNotEmpty);
  if (primaryIdx < 0) primaryIdx = 0;
  return MergedGroup<T>(
    key: key,
    primary: list[primaryIdx],
    alternates: [
      for (var i = 0; i < list.length; i++)
        if (i != primaryIdx) list[i],
    ],
  );
}

/// The chapter number a label names: "Chapter 12.5", "Ch. 12", "12 - Title".
double? chapterNumberFromLabel(String? label) {
  if (label == null || label.isEmpty) return null;
  final m = RegExp(
    r'(?:ch(?:apter|\.)?|ep(?:isode|\.)?)\s*(\d+(?:\.\d+)?)|^(\d+(?:\.\d+)?)\b',
    caseSensitive: false,
  ).firstMatch(label.trim());
  if (m == null) return null;
  return double.tryParse(m.group(1) ?? m.group(2) ?? '');
}

/// Where [chapters] keeps the chapter you were reading: the one numbered
/// [previousNumber], else the one with that label, else [fallbackIndex].
int bestMatchingChapterIndex(
  List<Episode> chapters, {
  String? previousLabel,
  double? previousNumber,
  int fallbackIndex = 0,
}) {
  if (chapters.isEmpty) return 0;
  final target = previousNumber ?? chapterNumberFromLabel(previousLabel);
  if (target != null) {
    for (var i = 0; i < chapters.length; i++) {
      final n = chapters[i].number ?? chapterNumberFromLabel(chapters[i].title);
      if (n != null && (n - target).abs() < 0.01) return i;
    }
  }
  final cleanPrev = normalizeTitleKey(previousLabel ?? '');
  if (cleanPrev.isNotEmpty) {
    for (var i = 0; i < chapters.length; i++) {
      if (normalizeTitleKey(chapters[i].title) == cleanPrev) return i;
    }
  }
  return fallbackIndex.clamp(0, chapters.length - 1);
}

/// Another site's copy of a title: enough to open it and to keep the link.
@immutable
class MangaMirror {
  const MangaMirror({
    required this.sourceId,
    required this.id,
    required this.url,
    required this.title,
    this.cover,
    this.coverHeaders,
  });

  final String sourceId;
  final String id;
  final String url;
  final String title;
  final String? cover;
  final Map<String, String>? coverHeaders;

  /// The result as a catalog item, for opening it like any other title.
  MediaItem get item => MediaItem(
    id: id,
    title: title,
    url: url,
    type: ProviderType.manga,
    sourceId: sourceId,
    cover: cover,
    coverHeaders: coverHeaders,
  );

  static MangaMirror of(MediaItem m) => MangaMirror(
    sourceId: m.sourceId,
    id: m.id,
    url: m.url,
    title: m.title,
    cover: m.cover,
    coverHeaders: m.coverHeaders,
  );

  Map<String, dynamic> toJson() => {
    'sourceId': sourceId,
    'id': id,
    'url': url,
    'title': title,
    if (cover != null) 'cover': cover,
    if (coverHeaders != null) 'coverHeaders': coverHeaders,
  };

  static MangaMirror? fromJson(Object? json) {
    if (json is! Map) return null;
    final sourceId = json['sourceId'];
    final id = json['id'];
    final url = json['url'];
    final title = json['title'];
    if (sourceId is! String || id is! String || url is! String) return null;
    if (title is! String) return null;
    final headers = json['coverHeaders'];
    return MangaMirror(
      sourceId: sourceId,
      id: id,
      url: url,
      title: title,
      cover: json['cover'] is String ? json['cover'] as String : null,
      coverHeaders: headers is Map
          ? {
              for (final e in headers.entries)
                if (e.value is String) '${e.key}': e.value as String,
            }
          : null,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is MangaMirror && other.sourceId == sourceId && other.id == id;

  @override
  int get hashCode => Object.hash(sourceId, id);
}

/// The mirror links the reader has for a title, kept in the `manga_merged`
/// box as `{title key: [mirror, …]}`.
abstract final class MergedMangaLinks {
  static const String boxName = 'manga_merged';

  static Box<dynamic>? get _box =>
      Hive.isBoxOpen(boxName) ? Hive.box<dynamic>(boxName) : null;

  /// Notifies listeners whenever a title's links change, so an open sheet can
  /// rebuild.
  static final ValueNotifier<int> revision = ValueNotifier<int>(0);

  static List<MangaMirror> linksFor(String titleKey) {
    final raw = _box?.get(titleKey);
    if (raw is! List) return const [];
    return [for (final x in raw) ?MangaMirror.fromJson(x)];
  }

  static Future<void> setLinks(String titleKey, List<MangaMirror> mirrors) async {
    final box = _box;
    if (box == null) return;
    final dedup = <String, MangaMirror>{
      for (final m in mirrors) '${m.sourceId}\u0000${m.id}': m,
    };
    if (dedup.isEmpty) {
      await box.delete(titleKey);
    } else {
      await box.put(titleKey, [
        for (final m in dedup.values) m.toJson(),
      ]);
    }
    revision.value++;
  }

  /// Adds the links not already kept for [titleKey]; a no-op when none is new.
  static Future<void> addAll(String titleKey, List<MangaMirror> mirrors) async {
    if (mirrors.isEmpty) return;
    final cur = linksFor(titleKey).toSet();
    final add = [
      for (final m in mirrors)
        if (!cur.contains(m)) m,
    ];
    if (add.isEmpty) return;
    await setLinks(titleKey, [...cur, ...add]);
  }

  static Future<void> removeLink(String titleKey, MangaMirror mirror) =>
      setLinks(titleKey, [
        for (final m in linksFor(titleKey))
          if (m != mirror) m,
      ]);

  /// The stored links as JSON, for a settings export.
  static Map<String, Object?> exportAll() {
    final box = _box;
    if (box == null) return const {};
    return {
      for (final key in box.keys)
        if (box.get(key) case final List<dynamic> l when l.isNotEmpty) '$key': l,
    };
  }

  /// Replaces the stored links with [data] (see [exportAll]).
  static Future<void> importAll(Map<String, Object?> data) async {
    final box = _box;
    if (box == null) return;
    await box.clear();
    for (final e in data.entries) {
      final raw = e.value;
      if (raw is! List) continue;
      final list = [for (final x in raw) ?MangaMirror.fromJson(x)];
      if (list.isNotEmpty) {
        await box.put(e.key, [
          for (final m in list) m.toJson(),
        ]);
      }
    }
    revision.value++;
  }

  /// [data] round-tripped through JSON, as a box holds it.
  static String encode(Map<String, Object?> data) => jsonEncode(data);
}
