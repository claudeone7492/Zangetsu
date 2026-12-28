// Two halves, each testing what it can without fighting the widget clock: the
// dialog is pure (it builds a config and pops it), and the screen reads what
// the manager already holds — installed in setUp, where real I/O runs.

import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:hive/hive.dart';
import 'package:watch_app/core/universal/universal_config.dart';
import 'package:watch_app/core/universal/universal_manager.dart';
import 'package:watch_app/core/universal/universal_presets.dart';
import 'package:watch_app/features/sources/site_sources_screen.dart';

void main() {
  late Directory dir;
  late UniversalManager manager;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('sites_test');
    Hive.init(dir.path);
    await Hive.openBox<dynamic>(UniversalManager.boxName);
    await GetIt.instance.reset();
    manager = UniversalManager(dio: Dio());
    await manager.init();
    GetIt.instance.registerSingleton<UniversalManager>(manager);
  });

  tearDown(() async {
    await GetIt.instance.reset();
    await Hive.close();
    await Hive.deleteFromDisk();
    await dir.delete(recursive: true);
  });

  group('AddSiteDialog', () {
    testWidgets('writes the picked family for the address given', (
      tester,
    ) async {
      final popped = await _open(tester);
      await tester.tap(find.text('One-series blog'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextField, 'Address'),
        '1punchman.example',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Name (optional)'),
        'One Punch Man',
      );
      await tester.tap(find.text('Add'));
      await tester.pumpAndSettle();

      final config = popped();
      expect(config, isNotNull);
      expect(config!.id, 'us-1punchman');
      expect(config.name, 'One Punch Man');
      expect(config.baseUrl, 'https://1punchman.example/');
      expect(config.type, 'manga');
      expect(presetIdOf(config.raw), 'one-series');
      // The dialog only builds it; the screen is what stores it.
      expect(manager.all, isEmpty);
    });

    testWidgets('a bare host becomes https and the name falls back to it', (
      tester,
    ) async {
      final popped = await _open(tester);
      await tester.enterText(
        find.widgetWithText(TextField, 'Address'),
        'mangasite.example',
      );
      await tester.tap(find.text('Add'));
      await tester.pumpAndSettle();

      final config = popped()!;
      expect(config.baseUrl, 'https://mangasite.example/');
      expect(config.name, 'mangasite');
      expect(presetIdOf(config.raw), 'madara');
    });

    testWidgets('an address that is not a site is refused, not returned', (
      tester,
    ) async {
      final popped = await _open(tester);
      await tester.enterText(find.widgetWithText(TextField, 'Address'), '///');
      await tester.tap(find.text('Add'));
      await tester.pumpAndSettle();

      expect(find.text('That address is not a site.'), findsOne);
      expect(popped(), isNull);
    });
  });

  group('site list', () {
    testWidgets('an empty list says how to start', (tester) async {
      await tester.pumpWidget(const MaterialApp(home: SiteSourcesScreen()));
      await tester.pumpAndSettle();
      expect(find.text('No sites yet. Add one from its address.'), findsOne);
    });

    testWidgets('a stored site is listed with the family it was added as', (
      tester,
    ) async {
      final madara = universalPresets
          .firstWhere((p) => p.id == 'madara')
          .configFor(name: 'Manga Site', baseUrl: 'https://mangasite.example/');
      final blog = universalPresets
          .firstWhere((p) => p.id == 'one-series')
          .configFor(name: 'One Punch Man', baseUrl: 'https://opm.example/');
      // Storing is real I/O: it only runs inside `runAsync`.
      await tester.runAsync(() => manager.installAll([madara, blog]));

      await tester.pumpWidget(const MaterialApp(home: SiteSourcesScreen()));
      await tester.pumpAndSettle();

      expect(find.text('Manga Site'), findsOne);
      expect(
        find.textContaining('Madara · https://mangasite.example/'),
        findsOne,
      );
      expect(find.text('One Punch Man'), findsOne);
      expect(find.textContaining('One-series blog'), findsOne);
      expect(
        find.text('No sites yet. Add one from its address.'),
        findsNothing,
      );
    });
  });
}

/// Pumps a button that opens [AddSiteDialog] and returns what it popped, so a
/// test can drive the dialog the way the Sites screen does.
Future<UniversalConfig? Function()> _open(WidgetTester tester) async {
  UniversalConfig? popped;
  await tester.pumpWidget(
    MaterialApp(
      home: Builder(
        builder: (ctx) => Scaffold(
          body: Center(
            child: TextButton(
              onPressed: () async {
                popped = await showDialog<UniversalConfig>(
                  context: ctx,
                  builder: (_) => const AddSiteDialog(),
                );
              },
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
  return () => popped;
}
