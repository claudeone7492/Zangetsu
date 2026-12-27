import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../core/ui/app_toast.dart';
import '../../core/vendored/translation/local_llama_ffi.dart';
import '../../core/vendored/translation/translation_models.dart';
import '../../core/vendored/translation/translation_service.dart';
import '../../core/vendored/translation/translation_settings.dart';
import 'reader_chrome.dart';

/// Where chapter translation is done, and with what.
///
/// The engine has always known several providers — the keyless one, the
/// OpenAI-shaped ones, Gemini, a self-hosted Ollama, and an on-device model —
/// but nothing in the app let a reader choose between them, so every chapter
/// went to the keyless endpoint whatever was configured here. This sheet is the
/// missing half: pick one, paste its key, say what language to translate into.
class AiTranslationSettingsSheet extends StatefulWidget {
  const AiTranslationSettingsSheet({super.key});

  static Future<void> show(BuildContext context) => showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (_) => const AiTranslationSettingsSheet(),
  );

  @override
  State<AiTranslationSettingsSheet> createState() =>
      _AiTranslationSettingsSheetState();
}

class _AiTranslationSettingsSheetState
    extends State<AiTranslationSettingsSheet> {
  TranslationProvider _provider = TranslationProvider.google;
  final _key = TextEditingController();
  final _model = TextEditingController();
  final _baseUrl = TextEditingController();
  final _target = TextEditingController();
  bool _busy = false;
  bool _loaded = false;
  String? _status;

  /// The on-device provider needs a native runtime this build does not carry;
  /// offering it would only produce a model download that can never run.
  bool get _ggufAvailable => LocalLlamaEngine.isRuntimeAvailable;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    await AiTranslationSettings.reloadIfNeeded();
    if (!mounted) return;
    setState(() {
      _provider = AiTranslationSettings.provider.value;
      _key.text = AiTranslationSettings.apiKeyFor(_provider);
      _model.text = AiTranslationSettings.modelFor(_provider);
      _baseUrl.text = AiTranslationSettings.baseUrlFor(_provider);
      _target.text = AiTranslationSettings.targetLanguage.value;
      _loaded = true;
    });
  }

  @override
  void dispose() {
    _key.dispose();
    _model.dispose();
    _baseUrl.dispose();
    _target.dispose();
    super.dispose();
  }

  Future<void> _pick(TranslationProvider provider) async {
    setState(() {
      _provider = provider;
      _key.text = AiTranslationSettings.apiKeyFor(provider);
      _model.text = AiTranslationSettings.modelFor(provider);
      _baseUrl.text = AiTranslationSettings.baseUrlFor(provider);
      _status = null;
    });
    await AiTranslationSettings.setProvider(provider);
  }

  Future<void> _test() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _status = null;
    });
    try {
      final sample = await AiTranslationService.instance.testConnection(
        provider: _provider,
        apiKey: _key.text.trim().isEmpty ? null : _key.text.trim(),
        model: _model.text.trim().isEmpty ? null : _model.text.trim(),
        baseUrl: _baseUrl.text.trim().isEmpty ? null : _baseUrl.text.trim(),
      );
      if (!mounted) return;
      setState(() => _status = 'Answered with “${sample.trim()}”');
    } catch (e) {
      if (!mounted) return;
      setState(
        () => _status = '$e'
            .replaceFirst('Bad state: ', '')
            .replaceFirst('Exception: ', ''),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _saveKey() async {
    await AiTranslationSettings.setApiKey(_provider, _key.text.trim());
    if (!mounted) return;
    showAppToast(context, 'Key saved');
  }

  Future<void> _saveModel() async {
    await AiTranslationSettings.setModel(_provider, _model.text.trim());
    await AiTranslationSettings.setBaseUrl(_provider, _baseUrl.text.trim());
  }

  @override
  Widget build(BuildContext context) {
    final providers = [
      for (final p in TranslationProvider.values)
        if (p != TranslationProvider.localGguf || _ggufAvailable) p,
    ];
    return ReaderSheetShell(
      child: SafeArea(
        top: false,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.85,
          ),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
            children: [
              Text('AI translation', style: AppText.headline),
              const SizedBox(height: 4),
              Text(
                'Where a translated chapter is made. Google is keyless; the '
                'rest need a key or a server of your own.',
                style: AppText.caption.copyWith(color: AppColors.textSecondary),
              ),
              const SizedBox(height: 12),
              if (!_loaded)
                const Padding(
                  padding: EdgeInsets.only(top: 24),
                  child: Center(child: CircularProgressIndicator()),
                )
              else ...[
                for (final p in providers)
                  // The sheet paints its own surface; a bare ListTile would
                  // announce that its ink has nowhere to land.
                  Material(
                    type: MaterialType.transparency,
                    child: ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(
                        p == _provider
                            ? Icons.radio_button_checked_rounded
                            : Icons.radio_button_unchecked_rounded,
                        color: p == _provider
                            ? AppColors.accent
                            : AppColors.textTertiary,
                      ),
                      title: Text(p.label, style: AppText.body),
                      subtitle: Text(
                        p.subtitle,
                        style: AppText.caption.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                      onTap: () => _pick(p),
                    ),
                  ),
                if (_provider.requiresKey) ...[
                  const SizedBox(height: 8),
                  _field(
                    controller: _key,
                    label: '${_provider.label} API key',
                    obscure: true,
                    onSubmitted: (_) => _saveKey(),
                  ),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton(
                      onPressed: _saveKey,
                      child: const Text('Save key'),
                    ),
                  ),
                ],
                if (_provider != TranslationProvider.google) ...[
                  _field(
                    controller: _model,
                    label: 'Model',
                    hint: _provider.defaultModel,
                    onSubmitted: (_) => _saveModel(),
                  ),
                  _field(
                    controller: _baseUrl,
                    label: 'Base URL',
                    hint: _provider.defaultBaseUrl.isEmpty
                        ? 'Server address'
                        : _provider.defaultBaseUrl,
                    onSubmitted: (_) => _saveModel(),
                  ),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton(
                      onPressed: _saveModel,
                      child: const Text('Save model and server'),
                    ),
                  ),
                ],
                _field(
                  controller: _target,
                  label: 'Translate into',
                  hint: 'en',
                  onSubmitted: (_) =>
                      AiTranslationSettings.setTargetLanguage(_target.text),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    FilledButton.tonal(
                      onPressed: _busy ? null : _test,
                      child: Text(_busy ? 'Asking…' : 'Test'),
                    ),
                  ],
                ),
                if (_status != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    _status!,
                    style: AppText.caption.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _field({
    required TextEditingController controller,
    required String label,
    String? hint,
    bool obscure = false,
    ValueChanged<String>? onSubmitted,
  }) => Padding(
    padding: const EdgeInsets.only(top: 10),
    child: TextField(
      controller: controller,
      obscureText: obscure,
      style: AppText.body,
      onSubmitted: onSubmitted,
      onEditingComplete: () {
        if (onSubmitted != null) onSubmitted(controller.text);
      },
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        isDense: true,
        filled: true,
        fillColor: AppColors.surface,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
      ),
    ),
  );
}
