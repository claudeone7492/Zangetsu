import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../core/ui/settings_widgets.dart';
import '../../core/vendored/usenet/usenet_settings.dart';
import '../../core/vendored/usenet/usenet_sources.dart';
import '../../l10n/l10n.dart';

/// Settings → Usenet → Ranking and filters: what a search keeps and in what
/// order it is shown. Everything here is saved as it changes.
class UsenetFiltersScreen extends StatelessWidget {
  const UsenetFiltersScreen({super.key});

  static Route<void> route() =>
      MaterialPageRoute(builder: (_) => const UsenetFiltersScreen());

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Scaffold(
      appBar: settingsAppBar(l10n.usenetRanking),
      body: ValueListenableBuilder<UsenetSources>(
        valueListenable: UsenetSourcesStore.current,
        builder: (context, s, _) => ListView(
          padding: const EdgeInsets.only(bottom: 32),
          children: [
            SettingsSectionLabel(l10n.usenetSort, first: true),
            SettingsCard(
              children: [
                SettingsTile(
                  icon: Icons.sort_rounded,
                  title: l10n.usenetSort,
                  subtitle: s.sort.label,
                  onTap: () => _pick<UsenetSort>(
                    context,
                    title: l10n.usenetSort,
                    values: UsenetSort.values,
                    selected: s.sort,
                    label: (v) => v.label,
                    onPick: (v) => _save(s.copyWith(sort: v), context),
                  ),
                ),
                SettingsTile(
                  icon: Icons.tune_rounded,
                  title: l10n.usenetPreset,
                  subtitle: s.preset.label,
                  onTap: () => _pick<UsenetPreset>(
                    context,
                    title: l10n.usenetPreset,
                    values: UsenetPreset.values,
                    selected: s.preset,
                    label: (v) => v.label,
                    onPick: (v) => _save(s.copyWith(preset: v), context),
                  ),
                ),
                SettingsTile(
                  icon: Icons.high_quality_rounded,
                  title: l10n.usenetMinResolution,
                  subtitle: s.minResolution == 0 ? '—' : '${s.minResolution}p',
                  onTap: () => _pick<int>(
                    context,
                    title: l10n.usenetMinResolution,
                    values: const [0, 480, 720, 1080, 2160],
                    selected: s.minResolution,
                    label: (v) => v == 0 ? '—' : '${v}p',
                    onPick: (v) => _save(s.copyWith(minResolution: v), context),
                  ),
                ),
                SettingsTile(
                  icon: Icons.sd_storage_rounded,
                  title: l10n.usenetMaxSize,
                  subtitle: s.maxSizeGb == 0 ? '—' : '${s.maxSizeGb} GB',
                  onTap: () => _pick<int>(
                    context,
                    title: l10n.usenetMaxSize,
                    values: const [0, 5, 10, 20, 50, 100],
                    selected: s.maxSizeGb,
                    label: (v) => v == 0 ? '—' : '$v GB',
                    onPick: (v) => _save(s.copyWith(maxSizeGb: v), context),
                  ),
                ),
                SettingsTile(
                  icon: Icons.event_available_rounded,
                  title: l10n.usenetMaxAge,
                  subtitle: s.maxAgeDays == 0 ? '—' : '${s.maxAgeDays}',
                  onTap: () => _pick<int>(
                    context,
                    title: l10n.usenetMaxAge,
                    values: const [0, 7, 30, 90, 365, 3650],
                    selected: s.maxAgeDays,
                    label: (v) => v == 0 ? '—' : '$v',
                    onPick: (v) => _save(s.copyWith(maxAgeDays: v), context),
                  ),
                ),
                SettingsTile(
                  icon: Icons.format_list_numbered_rounded,
                  title: l10n.usenetMaxResults,
                  subtitle: '${s.maxResults}',
                  onTap: () => _pick<int>(
                    context,
                    title: l10n.usenetMaxResults,
                    values: const [25, 50, 100, 200],
                    selected: s.maxResults,
                    label: (v) => '$v',
                    onPick: (v) => _save(s.copyWith(maxResults: v), context),
                  ),
                ),
              ],
            ),
            SettingsSectionLabel(l10n.usenetRanking),
            SettingsCard(
              children: [
                _Toggle(
                  title: l10n.usenetExcludeLowQuality,
                  value: s.excludeLowQuality,
                  onChanged: (v) =>
                      _save(s.copyWith(excludeLowQuality: v), context),
                ),
                _Toggle(
                  title: l10n.usenetExcludeFullDisc,
                  value: s.excludeFullDisc,
                  onChanged: (v) =>
                      _save(s.copyWith(excludeFullDisc: v), context),
                ),
                _Toggle(
                  title: l10n.usenetHideDuplicates,
                  value: s.hideDuplicates,
                  onChanged: (v) => _save(s.copyWith(hideDuplicates: v), context),
                ),
                _Toggle(
                  title: l10n.usenetShowReleaseNames,
                  value: s.showReleaseNames,
                  onChanged: (v) =>
                      _save(s.copyWith(showReleaseNames: v), context),
                ),
                _Toggle(
                  title: l10n.usenetIndexerFallback,
                  value: s.indexerFallback,
                  onChanged: (v) =>
                      _save(s.copyWith(indexerFallback: v), context),
                ),
                _Toggle(
                  title: l10n.usenetAvailableFirst,
                  value: s.availableFirst,
                  onChanged: (v) => _save(s.copyWith(availableFirst: v), context),
                ),
                _Toggle(
                  title: l10n.usenetProgressive,
                  value: s.progressiveResults,
                  onChanged: (v) =>
                      _save(s.copyWith(progressiveResults: v), context),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _save(UsenetSources next, BuildContext context) async {
    final problem = await UsenetSourcesStore.save(next);
    if (problem != null && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(problem), backgroundColor: AppColors.danger),
      );
    }
  }

  Future<void> _pick<T>(
    BuildContext context, {
    required String title,
    required List<T> values,
    required T selected,
    required String Function(T value) label,
    required Future<void> Function(T value) onPick,
  }) async {
    final picked = await showDialog<T>(
      context: context,
      builder: (ctx) => SimpleDialog(
        backgroundColor: AppColors.surface,
        title: Text(title, style: AppText.headline),
        children: [
          for (final v in values)
            ListTile(
              title: Text(label(v), style: AppText.body),
              trailing: v == selected
                  ? Icon(Icons.check_rounded, color: AppColors.accent)
                  : null,
              onTap: () => Navigator.pop(ctx, v),
            ),
        ],
      ),
    );
    if (picked != null) await onPick(picked);
  }
}

/// Settings → Usenet → Engine: how the engine process is run and how hard it
/// reads ahead. These are preferences, not keychain entries.
class UsenetEngineScreen extends StatefulWidget {
  const UsenetEngineScreen({super.key});

  static Route<void> route() =>
      MaterialPageRoute(builder: (_) => const UsenetEngineScreen());

  @override
  State<UsenetEngineScreen> createState() => _UsenetEngineScreenState();
}

class _UsenetEngineScreenState extends State<UsenetEngineScreen> {
  static const _profiles = ['lean', 'balanced', 'generous'];

  void _set<T>(Setting<T> setting, T value) {
    setting.set(value);
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Scaffold(
      appBar: settingsAppBar(l10n.usenetEngine),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 32),
        children: [
          SettingsSectionLabel(l10n.usenetEngine, first: true),
          SettingsCard(
            children: [
              SettingsTile(
                icon: Icons.memory_rounded,
                title: l10n.usenetMemoryProfile,
                subtitle: UsenetSettings.usenetProfile.value,
                onTap: () async {
                  final picked = await showDialog<String>(
                    context: context,
                    builder: (ctx) => SimpleDialog(
                      backgroundColor: AppColors.surface,
                      title: Text(l10n.usenetMemoryProfile, style: AppText.headline),
                      children: [
                        for (final p in _profiles)
                          ListTile(
                            title: Text(p, style: AppText.body),
                            trailing: p == UsenetSettings.usenetProfile.value
                                ? Icon(
                                    Icons.check_rounded,
                                    color: AppColors.accent,
                                  )
                                : null,
                            onTap: () => Navigator.pop(ctx, p),
                          ),
                      ],
                    ),
                  );
                  if (picked != null) _set(UsenetSettings.usenetProfile, picked);
                },
              ),
              _Toggle(
                title: l10n.usenetPrewarm,
                value: UsenetSettings.usenetPrewarm.value,
                onChanged: (v) => _set(UsenetSettings.usenetPrewarm, v),
              ),
              _Toggle(
                title: l10n.usenetCacheNzb,
                value: UsenetSettings.usenetCacheNzb.value,
                onChanged: (v) => _set(UsenetSettings.usenetCacheNzb, v),
              ),
              _Toggle(
                title: l10n.usenetPrefetch,
                value: UsenetSettings.usenetPrefetch.value,
                onChanged: (v) => _set(UsenetSettings.usenetPrefetch, v),
              ),
              _Toggle(
                title: l10n.usenetFallback,
                value: UsenetSettings.usenetFallback.value,
                onChanged: (v) => _set(UsenetSettings.usenetFallback, v),
              ),
              _Toggle(
                title: l10n.usenetHoleFilling,
                value: UsenetSettings.usenetHoleFilling.value,
                onChanged: (v) => _set(UsenetSettings.usenetHoleFilling, v),
              ),
              _Toggle(
                title: l10n.usenetAllowPrivate,
                value: UsenetSettings.usenetAllowPrivate.value,
                onChanged: (v) => _set(UsenetSettings.usenetAllowPrivate, v),
              ),
              SettingsTile(
                icon: Icons.speed_rounded,
                title: l10n.usenetMaxConnections,
                subtitle: UsenetSettings.usenetMaxConnections.value == 0
                    ? '—'
                    : '${UsenetSettings.usenetMaxConnections.value}',
                onTap: () async {
                  final picked = await showDialog<int>(
                    context: context,
                    builder: (ctx) => SimpleDialog(
                      backgroundColor: AppColors.surface,
                      title: Text(
                        l10n.usenetMaxConnections,
                        style: AppText.headline,
                      ),
                      children: [
                        for (final n in const [0, 4, 8, 16, 32, 64])
                          ListTile(
                            title: Text(
                              n == 0 ? '—' : '$n',
                              style: AppText.body,
                            ),
                            trailing:
                                n == UsenetSettings.usenetMaxConnections.value
                                ? Icon(
                                    Icons.check_rounded,
                                    color: AppColors.accent,
                                  )
                                : null,
                            onTap: () => Navigator.pop(ctx, n),
                          ),
                      ],
                    ),
                  );
                  if (picked != null) {
                    _set(UsenetSettings.usenetMaxConnections, picked);
                  }
                },
              ),
              SettingsTile(
                icon: Icons.fast_forward_rounded,
                title: l10n.usenetReadAhead,
                subtitle: UsenetSettings.usenetReadAhead.value == 0
                    ? '—'
                    : '${UsenetSettings.usenetReadAhead.value} MB',
                onTap: () async {
                  final picked = await showDialog<int>(
                    context: context,
                    builder: (ctx) => SimpleDialog(
                      backgroundColor: AppColors.surface,
                      title: Text(l10n.usenetReadAhead, style: AppText.headline),
                      children: [
                        for (final n in const [0, 16, 32, 64, 128])
                          ListTile(
                            title: Text(
                              n == 0 ? '—' : '$n MB',
                              style: AppText.body,
                            ),
                            trailing: n == UsenetSettings.usenetReadAhead.value
                                ? Icon(
                                    Icons.check_rounded,
                                    color: AppColors.accent,
                                  )
                                : null,
                            onTap: () => Navigator.pop(ctx, n),
                          ),
                      ],
                    ),
                  );
                  if (picked != null) _set(UsenetSettings.usenetReadAhead, picked);
                },
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Toggle extends StatelessWidget {
  const _Toggle({
    required this.title,
    required this.value,
    required this.onChanged,
  });

  final String title;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return SettingsTile(
      icon: Icons.toggle_on_outlined,
      title: title,
      subtitleMaxLines: null,
      trailing: Switch.adaptive(
        value: value,
        activeThumbColor: AppColors.accent,
        onChanged: onChanged,
      ),
    );
  }
}
