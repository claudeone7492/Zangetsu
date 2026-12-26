// The YouTube home rows are named in code and translated where they are drawn,
// because the provider that builds them has no BuildContext. That split is the
// one thing a pure translation test cannot see: if the English name and the
// table in section_titles.dart drift apart, the row quietly renders English on
// every locale. So the provider's own list is walked here, together with the
// pass-through every other provider's row title relies on.
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:watch_app/core/youtube/youtube_provider.dart';
import 'package:watch_app/features/home/section_titles.dart';
import 'package:watch_app/l10n/app_localizations.dart';

Future<String> _labelIn(WidgetTester tester, Locale locale, String title) async {
  late String label;
  await tester.pumpWidget(
    Localizations(
      locale: locale,
      delegates: AppLocalizations.localizationsDelegates,
      child: Builder(
        builder: (context) {
          label = sectionTitle(context, title);
          return const SizedBox.shrink();
        },
      ),
    ),
  );
  return label;
}

void main() {
  testWidgets('every topic row the provider builds has a label', (tester) async {
    for (final topic in YoutubeProvider.homeTopics) {
      // An unmapped title falls through unchanged, so a label that still
      // equals the English word means section_titles.dart lost this row.
      // Japanese rather than German: German keeps "Gaming" and "Comedy", so a
      // cognate would read as a missing mapping.
      final label = await _labelIn(tester, const Locale('ja'), topic.title);
      expect(
        label,
        isNot(topic.title),
        reason: 'YouTube row "${topic.title}" is not translated',
      );
    }
  });

  testWidgets('the labels are translated, not the English text', (tester) async {
    expect(await _labelIn(tester, const Locale('de'), 'Movies'), 'Filme');
    expect(await _labelIn(tester, const Locale('ja'), 'News'), 'ニュース');
    expect(await _labelIn(tester, const Locale('ar'), 'Gaming'), 'الألعاب');
    expect(await _labelIn(tester, const Locale('fr'), 'Comedy'), 'Humour');
  });

  testWidgets('a title that is not a topic passes through untouched', (
    tester,
  ) async {
    expect(
      await _labelIn(tester, const Locale('de'), 'Trending now'),
      'Trending now',
    );
    expect(
      await _labelIn(tester, const Locale('ja'), 'Continue watching'),
      'Continue watching',
    );
  });
}
