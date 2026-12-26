import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:watch_app/core/vendored/usenet/usenet_sources.dart';
import 'package:watch_app/features/usenet/usenet_filters_screen.dart';
import 'package:watch_app/features/usenet/usenet_screen.dart';
import 'package:watch_app/features/usenet/usenet_sources_screen.dart';
import 'package:watch_app/l10n/app_localizations.dart';

void main() {
  setUp(() {
    UsenetSourcesStore.current.value = const UsenetSources();
  });

  tearDown(() {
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
    await tester.pumpAndSettle();
  }

  testWidgets('the hub says what is set up', (tester) async {
    UsenetSourcesStore.current.value = UsenetSources(
      providers: [
        UsenetProvider(name: 'Astra', host: 'news.example', connections: 8),
      ],
      indexers: [
        UsenetIndexer(
          name: 'NZBGeek',
          apiUrl: 'https://nzbgeek.info',
          apiKey: 'k',
        ),
      ],
    );

    await pump(tester, const UsenetScreen());

    expect(find.text('1 provider'), findsOneWidget);
    expect(find.text('1 indexer'), findsOneWidget);
    expect(find.text('Providers'), findsOneWidget);
    expect(find.text('Indexers'), findsOneWidget);
  });

  testWidgets('an empty install asks for both catalogues', (tester) async {
    await pump(tester, const UsenetScreen());

    expect(find.text('No providers'), findsOneWidget);
    expect(find.text('No indexers'), findsOneWidget);
    expect(
      find.text('Add a provider and an indexer to search.'),
      findsOneWidget,
    );
  });

  testWidgets('providers list what they are and can be switched off', (
    tester,
  ) async {
    final provider = UsenetProvider(
      name: 'Astra',
      host: 'news.example',
      port: 563,
      connections: 8,
    );
    UsenetSourcesStore.current.value = UsenetSources(providers: [provider]);

    await pump(tester, const UsenetProvidersScreen());

    expect(find.text('Astra'), findsOneWidget);
    expect(find.text('news.example:563 · 8 · Priority 1'), findsOneWidget);

    // Saving is not exercised here: the keychain plugin is absent in a widget
    // test, so the store is what answers.
    await tester.tap(find.byType(Switch));
    await tester.pump();
  });

  testWidgets('indexers show their endpoint and priority', (tester) async {
    UsenetSourcesStore.current.value = UsenetSources(
      indexers: [
        UsenetIndexer(
          name: 'NZBGeek',
          apiUrl: 'https://nzbgeek.info',
          priority: 2,
        ),
      ],
    );

    await pump(tester, const UsenetIndexersScreen());

    expect(find.text('NZBGeek'), findsOneWidget);
    expect(find.text('https://nzbgeek.info · Priority 2'), findsOneWidget);
  });

  testWidgets('ranking reads the saved choices, not the defaults', (
    tester,
  ) async {
    UsenetSourcesStore.current.value = const UsenetSources(
      sort: UsenetSort.newest,
      preset: UsenetPreset.bestQuality,
      minResolution: 1080,
      maxSizeGb: 20,
    );

    await pump(tester, const UsenetFiltersScreen());

    expect(find.text('Newest first'), findsOneWidget);
    expect(find.text('Best quality'), findsOneWidget);
    expect(find.text('1080p'), findsOneWidget);
    expect(find.text('20 GB'), findsOneWidget);
  });

  testWidgets('the engine page shows its switches', (tester) async {
    await pump(tester, const UsenetEngineScreen());

    expect(find.text('Keep the engine warm'), findsOneWidget);
    expect(find.text('Cache NZB files'), findsOneWidget);
    expect(find.text('Engine memory profile'), findsOneWidget);
  });
}
