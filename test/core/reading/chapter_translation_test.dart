import 'package:flutter_test/flutter_test.dart';
import 'package:watch_app/core/reading/chapter_translation.dart';
import 'package:watch_app/core/vendored/translation/translation_models.dart';

void main() {
  test('the keyless provider is never the AI path', () {
    final choice = ChapterTranslationChoice.of(
      TranslationProvider.google,
      keyPresent: true,
    );

    expect(choice.usesAi, isFalse);
  });

  test('a provider that needs a key is used only when it has one', () {
    final withoutKey = ChapterTranslationChoice.of(
      TranslationProvider.openAi,
      keyPresent: false,
    );
    final withKey = ChapterTranslationChoice.of(
      TranslationProvider.openAi,
      keyPresent: true,
    );

    expect(withoutKey.usesAi, isFalse);
    expect(withKey.usesAi, isTrue);
    expect(withKey.provider, TranslationProvider.openAi);
  });

  test('a provider that needs no key is used as soon as it is chosen', () {
    final choice = ChapterTranslationChoice.of(
      TranslationProvider.ollama,
      keyPresent: false,
    );

    expect(choice.usesAi, isTrue);
  });
}
