import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../core/ui/settings_widgets.dart';
import '../../core/vendored/usenet/newznab.dart';
import '../../core/vendored/usenet/nntp.dart';
import '../../core/vendored/usenet/usenet_settings.dart';
import '../../core/vendored/usenet/usenet_sources.dart';
import '../../l10n/l10n.dart';

/// Settings → Usenet → Providers and Indexers: the two catalogues a search
/// needs. Providers are the NNTP accounts the engine reads articles from;
/// indexers are the Newznab endpoints its NZBs come from.
///
/// Both live in [UsenetSourcesStore] (the keychain), not in preferences: they
/// carry passwords and API keys.
class UsenetProvidersScreen extends StatelessWidget {
  const UsenetProvidersScreen({super.key});

  static Route<void> route() =>
      MaterialPageRoute(builder: (_) => const UsenetProvidersScreen());

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Scaffold(
      appBar: settingsAppBar(l10n.usenetProviders),
      body: _SourcesBody(
        title: l10n.usenetProviders,
        empty: l10n.usenetNoSources,
        addLabel: l10n.usenetAddProvider,
        entries: (sources) => [
          for (final p in sources.providers)
            _ProviderTile(provider: p, sources: sources),
        ],
        onAdd: (context) async {
          final made = await showDialog<UsenetProvider>(
            context: context,
            builder: (_) => const _ProviderEditor(),
          );
          if (made == null) return;
          await _save(
            UsenetSourcesStore.current.value.copyWith(
              providers: [...UsenetSourcesStore.current.value.providers, made],
            ),
            context,
          );
        },
      ),
    );
  }
}

/// The indexers half, same shape as the providers one.
class UsenetIndexersScreen extends StatelessWidget {
  const UsenetIndexersScreen({super.key});

  static Route<void> route() =>
      MaterialPageRoute(builder: (_) => const UsenetIndexersScreen());

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Scaffold(
      appBar: settingsAppBar(l10n.usenetIndexers),
      body: _SourcesBody(
        title: l10n.usenetIndexers,
        empty: l10n.usenetNoSources,
        addLabel: l10n.usenetAddIndexer,
        entries: (sources) => [
          for (final i in sources.indexers)
            _IndexerTile(indexer: i, sources: sources),
        ],
        onAdd: (context) async {
          final made = await showDialog<UsenetIndexer>(
            context: context,
            builder: (_) => const _IndexerEditor(),
          );
          if (made == null) return;
          await _save(
            UsenetSourcesStore.current.value.copyWith(
              indexers: [...UsenetSourcesStore.current.value.indexers, made],
            ),
            context,
          );
        },
      ),
    );
  }
}

Future<void> _save(UsenetSources next, BuildContext context) async {
  final problem = await UsenetSourcesStore.save(next);
  if (problem != null && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(problem), backgroundColor: AppColors.danger),
    );
  }
}

void _say(BuildContext context, String message) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
}

class _SourcesBody extends StatelessWidget {
  const _SourcesBody({
    required this.title,
    required this.empty,
    required this.addLabel,
    required this.entries,
    required this.onAdd,
  });

  final String title;
  final String empty;
  final String addLabel;
  final List<Widget> Function(UsenetSources sources) entries;
  final Future<void> Function(BuildContext context) onAdd;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<UsenetSources>(
      valueListenable: UsenetSourcesStore.current,
      builder: (context, sources, _) {
        final rows = entries(sources);
        return ListView(
          padding: const EdgeInsets.only(bottom: 32),
          children: [
            SettingsSectionLabel(title, first: true),
            if (rows.isEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                child: Text(empty, style: AppText.caption),
              )
            else
              SettingsCard(children: rows),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              child: OutlinedButton.icon(
                onPressed: () => onAdd(context),
                icon: const Icon(Icons.add_rounded),
                label: Text(addLabel),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _ProviderTile extends StatelessWidget {
  const _ProviderTile({required this.provider, required this.sources});

  final UsenetProvider provider;
  final UsenetSources sources;

  UsenetSources _with(UsenetProvider next) => sources.copyWith(
    providers: [
      for (final p in sources.providers) if (p.id == provider.id) next else p,
    ],
  );

  Future<void> _test(BuildContext context) async {
    _say(context, '…');
    final result = await testProvider(
      NntpTarget(
        host: provider.host,
        port: provider.port,
        tls: provider.tls,
        username: provider.username,
        password: provider.password,
      ),
      allowPrivate: UsenetSettings.usenetAllowPrivate.value,
    );
    if (context.mounted) {
      _say(context, nntpResultText(result, anonymous: provider.username.isEmpty));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return SettingsTile(
      icon: Icons.storage_rounded,
      title: provider.name.isEmpty ? provider.host : provider.name,
      subtitle:
          '${provider.host}:${provider.port} · ${provider.connections} · '
          '${l10n.usenetPriority} ${provider.priority}',
      subtitleMaxLines: 2,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Switch.adaptive(
            value: provider.enabled,
            activeThumbColor: AppColors.accent,
            onChanged: (v) => _save(_with(provider.copyWith(enabled: v)), context),
          ),
          PopupMenuButton<String>(
            onSelected: (choice) async {
              switch (choice) {
                case 'edit':
                  final next = await showDialog<UsenetProvider>(
                    context: context,
                    builder: (_) => _ProviderEditor(initial: provider),
                  );
                  if (next != null && context.mounted) {
                    await _save(_with(next), context);
                  }
                case 'test':
                  await _test(context);
                case 'delete':
                  await _save(
                    sources.copyWith(
                      providers: [
                        for (final p in sources.providers)
                          if (p.id != provider.id) p,
                      ],
                    ),
                    context,
                  );
              }
            },
            itemBuilder: (_) => [
              PopupMenuItem(value: 'edit', child: Text(l10n.edit)),
              PopupMenuItem(value: 'test', child: Text(l10n.usenetTestProvider)),
              PopupMenuItem(value: 'delete', child: Text(l10n.delete)),
            ],
          ),
        ],
      ),
    );
  }
}

class _IndexerTile extends StatelessWidget {
  const _IndexerTile({required this.indexer, required this.sources});

  final UsenetIndexer indexer;
  final UsenetSources sources;

  UsenetSources _with(UsenetIndexer next) => sources.copyWith(
    indexers: [
      for (final i in sources.indexers) if (i.id == indexer.id) next else i,
    ],
  );

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return SettingsTile(
      icon: Icons.travel_explore_rounded,
      title: indexer.name.isEmpty ? indexer.apiUrl : indexer.name,
      subtitle: '${indexer.apiUrl} · ${l10n.usenetPriority} ${indexer.priority}',
      subtitleMaxLines: 2,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Switch.adaptive(
            value: indexer.enabled,
            activeThumbColor: AppColors.accent,
            onChanged: (v) => _save(_with(indexer.copyWith(enabled: v)), context),
          ),
          PopupMenuButton<String>(
            onSelected: (choice) async {
              switch (choice) {
                case 'edit':
                  final next = await showDialog<UsenetIndexer>(
                    context: context,
                    builder: (_) => _IndexerEditor(initial: indexer),
                  );
                  if (next != null && context.mounted) {
                    await _save(_with(next), context);
                  }
                case 'test':
                  _say(context, '…');
                  final answer = await Newznab.instance.test(indexer);
                  if (context.mounted) _say(context, answer.message);
                case 'delete':
                  await _save(
                    sources.copyWith(
                      indexers: [
                        for (final i in sources.indexers)
                          if (i.id != indexer.id) i,
                      ],
                    ),
                    context,
                  );
              }
            },
            itemBuilder: (_) => [
              PopupMenuItem(value: 'edit', child: Text(l10n.edit)),
              PopupMenuItem(value: 'test', child: Text(l10n.usenetTestIndexer)),
              PopupMenuItem(value: 'delete', child: Text(l10n.delete)),
            ],
          ),
        ],
      ),
    );
  }
}

class _ProviderEditor extends StatefulWidget {
  const _ProviderEditor({this.initial});
  final UsenetProvider? initial;

  @override
  State<_ProviderEditor> createState() => _ProviderEditorState();
}

class _ProviderEditorState extends State<_ProviderEditor> {
  late final _name = TextEditingController(text: widget.initial?.name ?? '');
  late final _host = TextEditingController(text: widget.initial?.host ?? '');
  late final _port = TextEditingController(
    text: '${widget.initial?.port ?? 563}',
  );
  late final _user = TextEditingController(
    text: widget.initial?.username ?? '',
  );
  late final _pass = TextEditingController(
    text: widget.initial?.password ?? '',
  );
  late final _connections = TextEditingController(
    text: '${widget.initial?.connections ?? 20}',
  );
  late bool _tls = widget.initial?.tls ?? true;
  late int _priority = widget.initial?.priority ?? 1;
  String? _problem;

  @override
  void dispose() {
    for (final c in [_name, _host, _port, _user, _pass, _connections]) {
      c.dispose();
    }
    super.dispose();
  }

  void _done() {
    final p = (widget.initial ?? UsenetProvider()).copyWith(
      name: _name.text.trim(),
      host: _host.text.trim(),
      port: int.tryParse(_port.text.trim()) ?? 0,
      tls: _tls,
      username: _user.text.trim(),
      password: _pass.text,
      connections: int.tryParse(_connections.text.trim()) ?? 0,
      priority: _priority,
    );
    final problem = p.problem;
    if (problem != null) {
      setState(() => _problem = problem);
      return;
    }
    Navigator.pop(context, p);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return AlertDialog(
      backgroundColor: AppColors.surface,
      title: Text(
        widget.initial == null ? l10n.usenetAddProvider : l10n.edit,
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _Field(controller: _name, label: l10n.name),
            _Field(controller: _host, label: l10n.usenetHost),
            Row(
              children: [
                Expanded(
                  child: _Field(
                    controller: _port,
                    label: l10n.usenetPort,
                    number: true,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _Field(
                    controller: _connections,
                    label: l10n.connections,
                    number: true,
                  ),
                ),
              ],
            ),
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              value: _tls,
              activeThumbColor: AppColors.accent,
              title: Text(l10n.usenetTls, style: AppText.body),
              onChanged: (v) => setState(() => _tls = v),
            ),
            _Field(controller: _user, label: l10n.usenetUsername),
            _Field(controller: _pass, label: l10n.password, secret: true),
            _PriorityField(
              value: _priority,
              onChanged: (v) => setState(() => _priority = v),
            ),
            if (_problem case final p?)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(
                  p,
                  style: AppText.caption.copyWith(color: AppColors.danger),
                ),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.cancel),
        ),
        TextButton(onPressed: _done, child: Text(l10n.save)),
      ],
    );
  }
}

class _IndexerEditor extends StatefulWidget {
  const _IndexerEditor({this.initial});
  final UsenetIndexer? initial;

  @override
  State<_IndexerEditor> createState() => _IndexerEditorState();
}

class _IndexerEditorState extends State<_IndexerEditor> {
  late final _name = TextEditingController(text: widget.initial?.name ?? '');
  late final _url = TextEditingController(text: widget.initial?.apiUrl ?? '');
  late final _path = TextEditingController(
    text: widget.initial?.apiPath ?? '/api',
  );
  late final _key = TextEditingController(text: widget.initial?.apiKey ?? '');
  late int _priority = widget.initial?.priority ?? 1;
  late int? _fetch = widget.initial?.fetchLimit;
  String? _problem;

  @override
  void dispose() {
    for (final c in [_name, _url, _path, _key]) {
      c.dispose();
    }
    super.dispose();
  }

  void _done() {
    final i = (widget.initial ?? UsenetIndexer()).copyWith(
      name: _name.text.trim(),
      apiUrl: _url.text.trim(),
      apiPath: _path.text.trim(),
      apiKey: _key.text.trim(),
      priority: _priority,
      fetchLimit: () => _fetch,
    );
    final problem = i.problem;
    if (problem != null) {
      setState(() => _problem = problem);
      return;
    }
    Navigator.pop(context, i);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return AlertDialog(
      backgroundColor: AppColors.surface,
      title: Text(widget.initial == null ? l10n.usenetAddIndexer : l10n.edit),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _Field(controller: _name, label: l10n.name),
            _Field(controller: _url, label: l10n.usenetApiUrl),
            _Field(controller: _path, label: l10n.usenetApiPath),
            _Field(controller: _key, label: l10n.usenetApiKey, secret: true),
            _PriorityField(
              value: _priority,
              onChanged: (v) => setState(() => _priority = v),
            ),
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: DropdownButtonFormField<int?>(
                initialValue: _fetch,
                decoration: InputDecoration(labelText: l10n.usenetFetch),
                items: [
                  for (final choice in UsenetIndexer.fetchChoices)
                    DropdownMenuItem(
                      value: choice,
                      child: Text(UsenetIndexer.fetchLabel(choice)),
                    ),
                ],
                onChanged: (v) => setState(() => _fetch = v),
              ),
            ),
            if (_problem case final p?)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(
                  p,
                  style: AppText.caption.copyWith(color: AppColors.danger),
                ),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.cancel),
        ),
        TextButton(onPressed: _done, child: Text(l10n.save)),
      ],
    );
  }
}

class _Field extends StatelessWidget {
  const _Field({
    required this.controller,
    required this.label,
    this.number = false,
    this.secret = false,
  });

  final TextEditingController controller;
  final String label;
  final bool number;
  final bool secret;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: TextField(
        controller: controller,
        obscureText: secret,
        keyboardType: number ? TextInputType.number : TextInputType.text,
        inputFormatters: number
            ? [FilteringTextInputFormatter.digitsOnly]
            : null,
        decoration: InputDecoration(labelText: label),
      ),
    );
  }
}

class _PriorityField extends StatelessWidget {
  const _PriorityField({required this.value, required this.onChanged});

  final int value;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: DropdownButtonFormField<int>(
        initialValue: value,
        decoration: InputDecoration(labelText: l10n.usenetPriority),
        items: [
          for (var n = 1; n <= 5; n++)
            DropdownMenuItem(value: n, child: Text('$n')),
        ],
        onChanged: (v) {
          if (v != null) onChanged(v);
        },
      ),
    );
  }
}
