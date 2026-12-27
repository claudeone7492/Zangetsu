import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:watch_app/core/vendored/translation/local_llama_ffi.dart';
import 'package:watch_app/core/vendored/translation/translation_models.dart';
import 'package:watch_app/core/vendored/translation/translation_settings.dart';
import 'package:watch_app/features/reader/ai_translation_settings_sheet.dart';
import 'package:watch_app/l10n/app_localizations.dart';

Future<void> _open(WidgetTester tester) async {
  tester.view.physicalSize = const Size(900, 1800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: const Scaffold(body: AiTranslationSettingsSheet()),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
}

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await AiTranslationSettings.reload();
    await AiTranslationSettings.setProvider(TranslationProvider.google);
  });

  testWidgets('every provider the build can run is offered', (tester) async {
    await _open(tester);

    expect(find.text('Google Translate'), findsOneWidget);
    expect(find.text('Google Gemini'), findsOneWidget);
    expect(find.text('Ollama / Self-Hosted'), findsOneWidget);
    if (!LocalLlamaEngine.isRuntimeAvailable) {
      // No native runtime in this build, so the on-device provider would only
      // offer a download that could never run.
      expect(find.text('Offline AI (GGUF)'), findsNothing);
    }
  });

  testWidgets('choosing a provider that needs a key asks for one', (
    tester,
  ) async {
    await _open(tester);
    expect(find.text('Translate into'), findsOneWidget);
    expect(find.text('Google Gemini API key'), findsNothing);

    await tester.tap(find.text('Google Gemini'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Google Gemini API key'), findsOneWidget);
    expect(find.text('gemini-2.5-flash'), findsWidgets);
    expect(
      find.text('https://generativelanguage.googleapis.com/v1beta'),
      findsWidgets,
    );
    expect(AiTranslationSettings.provider.value, TranslationProvider.gemini);
  });

  testWidgets('the target language is remembered as typed', (tester) async {
    await _open(tester);

    await tester.enterText(
      find.widgetWithText(TextField, 'Translate into'),
      'fr',
    );
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(AiTranslationSettings.targetLanguage.value, 'fr');
  });
}
