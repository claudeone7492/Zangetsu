import '../vendored/translation/translation_models.dart';

/// Which engine a chapter should be translated with.
///
/// The reader has always gone to the keyless endpoint, even when the reader had
/// configured a provider of their own — the setting existed but nothing read it
/// here. Choosing is one question: does this provider have what it needs to run?
/// If not, the keyless endpoint still answers rather than the chapter failing.
class ChapterTranslationChoice {
  const ChapterTranslationChoice(this.provider, {required this.usesAi});

  final TranslationProvider provider;

  /// True when [provider] is not the keyless one and can actually run.
  final bool usesAi;

  factory ChapterTranslationChoice.of(
    TranslationProvider provider, {
    required bool keyPresent,
  }) {
    if (provider == TranslationProvider.google) {
      return const ChapterTranslationChoice(
        TranslationProvider.google,
        usesAi: false,
      );
    }
    return ChapterTranslationChoice(
      provider,
      usesAi: !provider.requiresKey || keyPresent,
    );
  }
}
