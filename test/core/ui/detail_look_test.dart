import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:watch_app/core/ui/detail_look.dart';
import 'package:watch_app/core/ui/header_prefs.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    // Each test gets its own store: a box left open would carry the last
    // test's choice into this one.
    await Hive.close();
    Hive.init(await const _Temp().path());
  });

  test('a title page is new until someone says otherwise', () async {
    await Hive.openBox<dynamic>(DetailLook.boxName);
    await DetailLook.load();

    expect(DetailLook.page, DetailPage.fresh);
    expect(DetailLook.classic, isFalse);
  });

  test('the choice is kept, and read back on the next start', () async {
    final box = await Hive.openBox<dynamic>(DetailLook.boxName);
    await DetailLook.load();

    await DetailLook.set(DetailPage.classic);

    expect(box.get('detailPage'), 'old');
    expect(DetailLook.classic, isTrue);

    // The next start reads the same box, as the boot path does.
    await Hive.close();
    Hive.init(await const _Temp().path());
    final again = await Hive.openBox<dynamic>(DetailLook.boxName);
    await again.put('detailPage', 'old');
    await DetailLook.load();
    expect(DetailLook.page, DetailPage.classic);
  });

  test('an unknown value is the new page, not a crash', () async {
    final box = await Hive.openBox<dynamic>(DetailLook.boxName);
    await box.put('detailPage', 'glass-3');
    await DetailLook.load();

    expect(DetailLook.page, DetailPage.fresh);
  });

  test('a page redraws when the look changes', () async {
    await Hive.openBox<dynamic>(DetailLook.boxName);
    await DetailLook.load();
    var redraws = 0;
    void listen() => redraws++;
    DetailLook.revision.addListener(listen);
    addTearDown(() => DetailLook.revision.removeListener(listen));

    await DetailLook.set(DetailPage.classic);

    expect(redraws, 1);
  });

  test(
    'the classic artwork runs past the banner and stops at the screen',
    () async {
      await Hive.openBox<dynamic>(DetailLook.boxName);
      await DetailLook.load();
      expect(DetailLook.heroHeight(screen: 800, headerFactor: 1), 320);

      await DetailLook.set(DetailPage.classic);

      // A phone's first screen: most of it, not a banner.
      expect(DetailLook.heroHeight(screen: 800, headerFactor: 1), 496);
      // A tablet's, where a share would be taller than the words need.
      expect(DetailLook.heroHeight(screen: 1400, headerFactor: 1), 620);
      // A short screen still gets a page, not a sliver.
      expect(DetailLook.heroHeight(screen: 400, headerFactor: 1), 360);
      // And the header-height preference still applies on top.
      expect(DetailLook.heroHeight(screen: 800, headerFactor: 1.5), 744);
    },
  );

  test('the title page and the header height share one box', () async {
    final box = await Hive.openBox<dynamic>(DetailLook.boxName);
    await HeaderPrefs.load();
    await DetailLook.set(DetailPage.classic);
    await HeaderPrefs.setPercent(150);

    expect(box.get('detailPage'), 'old');
    expect(box.get('headerHeightPercent'), 150);
  });
}

/// A throwaway directory per box: `Hive.init` runs once per test here.
class _Temp {
  const _Temp();
  Future<String> path() async {
    final dir = await Directory.systemTemp.createTemp('detail_look');
    return dir.path;
  }
}
