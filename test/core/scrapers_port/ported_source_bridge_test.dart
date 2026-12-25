import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:watch_app/core/scrapers_port/anime/anime_registry.dart';
import 'package:watch_app/core/scrapers_port/ported_source_bridge.dart';
import 'package:watch_app/core/scrapers_port/ported_source_settings.dart';

void main() {
  late Directory dir;

  setUpAll(() async {
    dir = await Directory.systemTemp.createTemp('ported_prefs');
    Hive.init(dir.path);
  });

  tearDownAll(() async {
    await Hive.close();
    await dir.delete(recursive: true);
  });

  setUp(() async {
    final box = await Hive.openBox(PortedSourceSettings.boxName);
    await box.clear();
    PortedSourceSettings.instance.debugReset(loaded: false);
  });

  test('a film needs only its TMDB id', () {
    final q = PortedSources.queryFor(tmdbId: 603, isTv: false);
    expect(q, isNotNull);
    expect(q!.tmdbId, 603);
    expect(q.isTv, isFalse);
  });

  test('a show needs a season and an episode number', () {
    expect(PortedSources.queryFor(tmdbId: 1399, isTv: true), isNull);
    expect(PortedSources.queryFor(tmdbId: 1399, isTv: true, season: 1), isNull);
    final q = PortedSources.queryFor(
      tmdbId: 1399,
      isTv: true,
      season: 2,
      episodeNumber: 5.0,
    );
    expect(q, isNotNull);
    expect(q!.season, 2);
    expect(q.episode, 5);
  });

  test('no TMDB id means nothing to ask', () {
    expect(PortedSources.queryFor(tmdbId: null, isTv: false), isNull);
    expect(PortedSources.queryFor(tmdbId: 0, isTv: false), isNull);
  });

  test('the set is off until asked for, and every source starts on', () async {
    final settings = PortedSourceSettings.instance;
    await settings.load();
    expect(settings.isOn, isFalse);
    expect(settings.enabledCount, settings.enabledIds.length);
    expect(settings.enabledIds, isNotEmpty);
    expect(settings.enabledIds.every(settings.isEnabled), isTrue);
  });

  test('switches persist across a reload', () async {
    final settings = PortedSourceSettings.instance;
    await settings.load();
    await settings.setOn(true);
    await settings.setEnabled('cinejoy', false);

    settings.debugReset(loaded: false);
    await settings.load();

    expect(settings.isOn, isTrue);
    expect(settings.isEnabled('cinejoy'), isFalse);
    expect(settings.enabledIds, isNot(contains('cinejoy')));
  });

  test('enable all switches the set on and clears the off list', () async {
    final settings = PortedSourceSettings.instance;
    await settings.load();
    await settings.setEnabled('vidrock', false);
    await settings.setAll(true);

    expect(settings.isOn, isTrue);
    expect(settings.enabledIds.length, settings.enabledIds.toSet().length);
    expect(settings.enabledIds, contains('vidrock'));
  });

  test('anime servers are on by default and switch independently', () async {
    final settings = PortedSourceSettings.instance;
    await settings.load();
    expect(settings.animeEnabledIds.length, workingAnimeServers.length);

    await settings.setAnimeEnabled('MegaPlay', false);
    expect(settings.isAnimeEnabled('MegaPlay'), isFalse);
    expect(settings.animeEnabledIds, isNot(contains('MegaPlay')));
    // A film source switch is a different list.
    expect(settings.isEnabled('cinejoy'), isTrue);
  });

  test('enable all covers anime too', () async {
    final settings = PortedSourceSettings.instance;
    await settings.load();
    await settings.setAnimeEnabled('ANV', false);
    await settings.setAll(true);
    expect(settings.animeEnabledIds, contains('ANV'));
  });

  test('anime switches persist across a reload', () async {
    final settings = PortedSourceSettings.instance;
    await settings.load();
    await settings.setOn(true);
    await settings.setAnimeEnabled('ZokoAnime', false);

    settings.debugReset(loaded: false);
    await settings.load();

    expect(settings.isAnimeEnabled('ZokoAnime'), isFalse);
    expect(settings.isAnimeEnabled('MegaPlay'), isTrue);
  });

  test(
    'a disabled set resolves to nothing without touching the network',
    () async {
      final settings = PortedSourceSettings.instance;
      await settings.load();
      await settings.setOn(false);
      final out = await PortedSources.resolve(
        PortedSources.queryFor(tmdbId: 603, isTv: false)!,
      );
      expect(out, isEmpty);
    },
  );
}
