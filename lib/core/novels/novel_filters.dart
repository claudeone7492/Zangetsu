import 'package:flutter/foundation.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../hive/safe_box.dart';

/// One choice a source offers under one filter (a genre, a sort order).
class NovelFilterOption {
  const NovelFilterOption({required this.label, required this.value});

  final String label;
  final String value;
}

/// One filter a source declares, in the shape its plugin reports it.
///
/// A plugin answers its `filters` as a schema — each key naming a `type`
/// (`Picker`, `Switch`, `Text`…), a `label`, the options it accepts and the
/// value it starts at. That schema is the only description of a source's filters
/// that exists: there is no shared vocabulary of genres across 300 sites, so the
/// sheet can only show what each plugin says about itself.
class NovelFilterField {
  const NovelFilterField({
    required this.key,
    required this.label,
    required this.type,
    required this.defaultValue,
    this.options = const [],
  });

  final String key;
  final String label;

  /// The plugin's own type name: `Picker`, `CheckBox`, `Switch`, `Text`, …
  final String type;

  /// What the plugin starts at: a string, a list of strings, or a bool.
  final Object? defaultValue;

  final List<NovelFilterOption> options;

  bool get isMulti => defaultValue is List;

  bool get isSwitch =>
      type == 'Switch' || type == 'CheckBox' || defaultValue is bool;

  List<String> get defaultValues => switch (defaultValue) {
    final List list => [for (final v in list) '$v'],
    null => const [],
    final v => ['$v'],
  };
}

/// [schema] — a plugin's `filters` — as fields, in the order the plugin listed
/// them, skipping anything that is not a filter-shaped map.
List<NovelFilterField> novelFilterFields(Map<String, dynamic> schema) {
  final out = <NovelFilterField>[];
  for (final entry in schema.entries) {
    final raw = entry.value;
    if (raw is! Map) continue;
    final cfg = Map<String, dynamic>.from(raw);
    final type = '${cfg['type'] ?? 'Picker'}';
    final label = '${cfg['label'] ?? entry.key}'.trim();
    final options = <NovelFilterOption>[
      for (final o
          in (cfg['options'] is List ? cfg['options'] as List : const []))
        if (o is Map && o['value'] != null)
          NovelFilterOption(
            label: '${o['label'] ?? o['value']}',
            value: '${o['value']}',
          ),
    ];
    // A picker with nothing to pick, or a text filter the plugin gave no
    // default, would be a control that cannot change the answer.
    if (options.isEmpty && !_isFreeText(type) && cfg['value'] == null) continue;
    out.add(
      NovelFilterField(
        key: entry.key,
        label: label.isEmpty ? entry.key : label,
        type: type,
        defaultValue: cfg['value'],
        options: options,
      ),
    );
  }
  return out;
}

bool _isFreeText(String type) =>
    type == 'Text' || type == 'TextInput' || type == 'Number';

/// The `filters` argument a plugin's `popularNovels` expects.
///
/// LNReader passes one object per key carrying that filter's `type` and the
/// `value` picked, so a plugin that reads `filters.sort.value` finds it. Only
/// keys the user actually set are sent, plus the plugin's own defaults for the
/// rest: sending nothing is how "no opinion" reads.
Map<String, Object?> novelFilterPayload(
  List<NovelFilterField> fields,
  Map<String, Object?> chosen,
) {
  final out = <String, Object?>{};
  for (final field in fields) {
    final value = chosen.containsKey(field.key)
        ? chosen[field.key]
        : field.defaultValue;
    if (value == null) continue;
    if (value is String && value.isEmpty) continue;
    if (value is List && value.isEmpty) continue;
    out[field.key] = {'type': field.type, 'value': value};
  }
  return out;
}

/// What the user picked per source, remembered so a source page keeps its
/// filters between visits.
///
/// Kept in its own box rather than in a settings backup: a filter is how a site
/// is browsed here, and another device's choice for the same site is not
/// obviously right.
class NovelFilterStore {
  const NovelFilterStore._();

  static const String boxName = 'novel_filters';

  /// Bumped on change so an open source page reloads its list.
  static final ValueNotifier<int> revision = ValueNotifier<int>(0);

  static final Map<String, Map<String, Object?>> _bySource = {};

  static Map<String, Object?> valuesFor(String sourceId) =>
      Map.unmodifiable(_bySource[sourceId] ?? const {});

  static bool anySet(String sourceId) =>
      valuesFor(sourceId).values.any(_isMeaningful);

  static Future<void> load() async {
    final box = await _box();
    if (box == null) return;
    _bySource
      ..clear()
      ..addAll({
        for (final key in box.keys)
          if (box.get(key) is Map)
            '$key': {
              for (final e in (box.get(key) as Map).entries)
                '${e.key}': e.value,
            },
      });
  }

  static Future<void> setFor(
    String sourceId,
    Map<String, Object?> chosen,
  ) async {
    final kept = {
      for (final e in chosen.entries)
        if (_isMeaningful(e.value)) e.key: e.value,
    };
    if (kept.isEmpty) {
      _bySource.remove(sourceId);
    } else {
      _bySource[sourceId] = kept;
    }
    revision.value++;
    final box = await _box();
    if (box == null) return;
    if (kept.isEmpty) {
      await box.delete(sourceId);
    } else {
      await box.put(sourceId, kept);
    }
  }

  /// The box, or null when storage is not available (a test, a platform with
  /// no writable directory): the picks then live for this run only, which is
  /// better than a filter sheet that throws.
  static Future<Box<dynamic>?> _box() async {
    if (Hive.isBoxOpen(boxName)) return Hive.box<dynamic>(boxName);
    if (!hiveReady) return null;
    try {
      return await openBoxSafely<dynamic>(boxName);
    } catch (_) {
      return null;
    }
  }

  static bool _isMeaningful(Object? value) => switch (value) {
    null => false,
    final String s => s.isNotEmpty,
    final List l => l.isNotEmpty,
    final bool b => b,
    _ => true,
  };
}
