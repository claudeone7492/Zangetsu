import 'package:flutter/material.dart';

import '../../core/theme/app_text.dart';
import '../../core/ui/settings_widgets.dart';
import '../../core/vendored/usenet/usenet_settings.dart';
import '../../core/vendored/usenet/usenet_sources.dart';
import '../../l10n/l10n.dart';
import 'usenet_filters_screen.dart';
import 'usenet_search_screen.dart';
import 'usenet_sources_screen.dart';

/// Settings → Sources → Usenet: the hub of VyseTV's built-in Usenet source.
///
/// It holds the catalogues and the switches — your NNTP providers, your Newznab
/// indexers, the filters and the engine's own settings. Releases are searched
/// by [UsenetSearchScreen], which is also where a pick is opened and played.
class UsenetScreen extends StatelessWidget {
  const UsenetScreen({super.key});

  static Route<void> route() =>
      MaterialPageRoute(builder: (_) => const UsenetScreen());

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Scaffold(
      appBar: settingsAppBar(l10n.usenet),
      body: ValueListenableBuilder<UsenetSources>(
        valueListenable: UsenetSourcesStore.current,
        builder: (context, sources, _) => ListView(
          padding: const EdgeInsets.only(bottom: 32),
          children: [
            SettingsSectionLabel(l10n.usenet, first: true),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
              child: Text(l10n.usenetBlurb, style: AppText.caption),
            ),
            SettingsCard(
              children: [
                SettingsTile(
                  icon: Icons.search_rounded,
                  iconAccent: true,
                  title: l10n.usenetSearchReleases,
                  subtitle: sources.usable
                      ? l10n.usenet
                      : l10n.usenetNoSources,
                  onTap: () => Navigator.push(context, UsenetSearchScreen.route()),
                ),
                SettingsTile(
                  icon: Icons.storage_rounded,
                  title: l10n.usenetProviders,
                  subtitle: l10n.usenetProvidersCount(sources.providers.length),
                  onTap: () =>
                      Navigator.push(context, UsenetProvidersScreen.route()),
                ),
                SettingsTile(
                  icon: Icons.travel_explore_rounded,
                  title: l10n.usenetIndexers,
                  subtitle: l10n.usenetIndexersCount(sources.indexers.length),
                  onTap: () =>
                      Navigator.push(context, UsenetIndexersScreen.route()),
                ),
              ],
            ),
            SettingsSectionLabel(l10n.usenetRanking),
            SettingsCard(
              children: [
                SettingsTile(
                  icon: Icons.sort_rounded,
                  title: l10n.usenetRanking,
                  subtitle: '${sources.preset.label} · ${sources.sort.label}',
                  onTap: () =>
                      Navigator.push(context, UsenetFiltersScreen.route()),
                ),
                SettingsTile(
                  icon: Icons.memory_rounded,
                  title: l10n.usenetEngine,
                  subtitle: UsenetSettings.usenetProfile.value,
                  onTap: () =>
                      Navigator.push(context, UsenetEngineScreen.route()),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
