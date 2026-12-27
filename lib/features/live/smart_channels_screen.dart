import 'package:flutter/material.dart';

import '../../core/live/live_smart_channels.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';

/// The rules behind the smart-channel pills: a name and the words a channel
/// must contain to join it.
class SmartChannelsScreen extends StatefulWidget {
  const SmartChannelsScreen({super.key});

  @override
  State<SmartChannelsScreen> createState() => _SmartChannelsScreenState();
}

class _SmartChannelsScreenState extends State<SmartChannelsScreen> {
  @override
  void initState() {
    super.initState();
    LiveSmartChannels.rules.addListener(_rebuild);
  }

  @override
  void dispose() {
    LiveSmartChannels.rules.removeListener(_rebuild);
    super.dispose();
  }

  void _rebuild() {
    if (mounted) setState(() {});
  }

  Future<void> _add() async {
    final label = TextEditingController();
    final words = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: Text('New smart channel', style: AppText.title),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: label,
              autofocus: true,
              style: AppText.body,
              decoration: const InputDecoration(labelText: 'Name'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: words,
              style: AppText.body,
              decoration: const InputDecoration(
                labelText: 'Words in the channel name',
                helperText: 'Separate with commas: bein sports, sky sports',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    if (label.text.trim().isEmpty || words.text.trim().isEmpty) return;
    await LiveSmartChannels.add(label.text, words.text);
  }

  @override
  Widget build(BuildContext context) {
    final rules = LiveSmartChannels.rules.value;
    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        title: const Text('Smart channels'),
        actions: [
          IconButton(
            key: const ValueKey('smart-add'),
            icon: const Icon(Icons.add),
            tooltip: 'New smart channel',
            onPressed: _add,
          ),
        ],
      ),
      body: rules.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Text(
                  'A smart channel gathers every channel whose name contains '
                  'the words you give it — across the bundled catalogue and '
                  'every playlist you added. It shows up as a pill in Live TV.',
                  textAlign: TextAlign.center,
                  style: AppText.body.copyWith(color: AppColors.textSecondary),
                ),
              ),
            )
          : ListView.separated(
              itemCount: rules.length,
              separatorBuilder: (_, _) => const Divider(height: 1),
              itemBuilder: (context, i) {
                final rule = rules[i];
                return ListTile(
                  key: ValueKey('smart-rule-${rule.id}'),
                  title: Text(rule.label, style: AppText.body),
                  subtitle: Text(
                    rule.keywords.join(', '),
                    style: AppText.caption,
                  ),
                  trailing: IconButton(
                    icon: const Icon(Icons.delete_outline),
                    tooltip: 'Remove',
                    onPressed: () => LiveSmartChannels.remove(rule.id),
                  ),
                );
              },
            ),
    );
  }
}
