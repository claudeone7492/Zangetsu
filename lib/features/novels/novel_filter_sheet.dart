import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';

import '../../core/lnreader/lnreader_manager.dart';
import '../../core/novels/novel_filters.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';

/// The filters one novel source declares, opened from its source page.
///
/// What the sheet offers is whatever the plugin says about itself — one site's
/// `sort` is another's `order` and only a third has `status` — so the controls
/// are built from the schema rather than from a fixed list of genres.
class NovelFilterSheet extends StatefulWidget {
  const NovelFilterSheet({
    super.key,
    required this.sourceId,
    required this.name,
    this.fieldsLoader,
  });

  final String sourceId;
  final String name;

  /// Where the fields come from. The plugin's own schema by default; a test
  /// hands in a fixed set instead of standing up the JS runtime.
  final Future<List<NovelFilterField>> Function()? fieldsLoader;

  /// Opens the sheet and hands back whether the filters changed.
  static Future<bool> show(
    BuildContext context, {
    required String sourceId,
    required String name,
  }) async {
    final changed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      builder: (_) => NovelFilterSheet(sourceId: sourceId, name: name),
    );
    return changed ?? false;
  }

  @override
  State<NovelFilterSheet> createState() => _NovelFilterSheetState();
}

class _NovelFilterSheetState extends State<NovelFilterSheet> {
  List<NovelFilterField> _fields = const [];
  final Map<String, Object?> _chosen = {};
  final Map<String, TextEditingController> _texts = {};
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    var fields = const <NovelFilterField>[];
    if (widget.fieldsLoader case final load?) {
      fields = await load();
    } else if (GetIt.instance.isRegistered<LnReaderManager>()) {
      final manager = GetIt.instance<LnReaderManager>();
      try {
        await manager.ensureLoaded(widget.sourceId);
        fields = novelFilterFields(manager.filtersFor(widget.sourceId));
      } catch (_) {
        // A plugin that will not load has no filters to offer; the page still
        // browses with whatever was saved before.
      }
    }
    final saved = NovelFilterStore.valuesFor(widget.sourceId);
    if (!mounted) return;
    for (final controller in _texts.values) {
      controller.dispose();
    }
    _texts
      ..clear()
      ..addAll({
        for (final field in fields)
          if (field.options.isEmpty && !field.isSwitch)
            field.key: TextEditingController(
              text: '${saved[field.key] ?? field.defaultValue ?? ''}',
            ),
      });
    setState(() {
      _fields = fields;
      _chosen
        ..clear()
        ..addAll(saved);
      _loading = false;
    });
  }

  @override
  void dispose() {
    for (final controller in _texts.values) {
      controller.dispose();
    }
    super.dispose();
  }

  Object? _valueOf(NovelFilterField field) =>
      _chosen.containsKey(field.key) ? _chosen[field.key] : field.defaultValue;

  void _set(NovelFilterField field, Object? value) {
    setState(() {
      if (value == null ||
          (value is String && value.isEmpty) ||
          (value is List && value.isEmpty)) {
        _chosen.remove(field.key);
      } else {
        _chosen[field.key] = value;
      }
    });
  }

  Future<void> _apply() async {
    await NovelFilterStore.setFor(widget.sourceId, _chosen);
    if (mounted) Navigator.of(context).pop(true);
  }

  Future<void> _reset() async {
    await NovelFilterStore.setFor(widget.sourceId, const {});
    if (mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          left: 20,
          right: 20,
          top: 18,
          bottom: MediaQuery.of(context).viewInsets.bottom + 18,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Filters', style: AppText.title),
            const SizedBox(height: 4),
            Text(
              widget.name,
              style: AppText.caption.copyWith(color: AppColors.textSecondary),
            ),
            const SizedBox(height: 16),
            if (_loading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_fields.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 20),
                child: Text(
                  'This source offers no filters.',
                  style: AppText.caption.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              )
            else
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [for (final field in _fields) _fieldOf(field)],
                  ),
                ),
              ),
            const SizedBox(height: 12),
            Row(
              children: [
                TextButton(onPressed: _reset, child: const Text('Reset')),
                const Spacer(),
                FilledButton(onPressed: _apply, child: const Text('Apply')),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _fieldOf(NovelFilterField field) {
    if (field.isSwitch) {
      return SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(field.label, style: AppText.body),
        value: _valueOf(field) == true,
        onChanged: (on) => _set(field, on),
      );
    }
    if (field.options.isEmpty) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: TextField(
          controller: _texts[field.key],
          style: AppText.body,
          decoration: InputDecoration(
            labelText: field.label,
            border: const OutlineInputBorder(),
          ),
          onChanged: (text) => _set(field, text.trim()),
        ),
      );
    }
    final raw = _valueOf(field);
    final selected = raw is List
        ? {for (final v in raw) '$v'}
        : {'${raw ?? ''}'};
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(field.label, style: AppText.body),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final option in field.options)
                ChoiceChip(
                  label: Text(option.label),
                  selected: selected.contains(option.value),
                  onSelected: (on) {
                    if (!field.isMulti) {
                      _set(field, on ? option.value : '');
                      return;
                    }
                    final next = {...selected};
                    on ? next.add(option.value) : next.remove(option.value);
                    _set(field, next.toList());
                  },
                ),
            ],
          ),
        ],
      ),
    );
  }
}
