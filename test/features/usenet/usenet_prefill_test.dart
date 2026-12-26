import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:watch_app/core/vendored/usenet/usenet_sources.dart';
import 'package:watch_app/core/vendored/usenet/usenet_streams.dart';
import 'package:watch_app/features/usenet/usenet_search_screen.dart';
import 'package:watch_app/l10n/app_localizations.dart';

/// The Sources sheet hands a title to this screen, so the viewer never retypes
/// what they just tapped. With no indexer configured the search itself is a
/// no-op, which keeps this a test of the handover rather than of the network.
void main() {
  setUp(() {
    UsenetSourcesStore.current.value = const UsenetSources();
  });

  Future<void> pump(WidgetTester tester, Widget screen) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: screen,
      ),
    );
    await tester.pump();
  }

  testWidgets('a series arrives with its season and episode filled in', (
    tester,
  ) async {
    await pump(
      tester,
      const UsenetSearchScreen(
        initial: AddonTarget(
          type: 'series',
          title: 'Frieren',
          year: 2023,
          season: 2,
          episode: 7,
        ),
      ),
    );

    expect(find.text('Frieren'), findsOneWidget);
    expect(find.text('2023'), findsOneWidget);
    expect(find.text('2'), findsOneWidget);
    expect(find.text('7'), findsOneWidget);
  });

  testWidgets('a film leaves the season and episode fields alone', (
    tester,
  ) async {
    await pump(
      tester,
      const UsenetSearchScreen(
        initial: AddonTarget(type: 'movie', title: 'Arrival', year: 2016),
      ),
    );

    expect(find.text('Arrival'), findsOneWidget);
    // A film hides the season and episode fields entirely, so there is no
    // stray "1" left over from a series search.
    expect(find.text('Season'), findsNothing);
  });

  testWidgets('opening it plainly starts empty', (tester) async {
    await pump(tester, const UsenetSearchScreen());
    expect(find.text('Frieren'), findsNothing);
  });
}
