import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:watch_app/core/models/video_source.dart';
import 'package:watch_app/core/playback/last_source.dart';

VideoSource src(
  String url, {
  String? quality,
  String? label,
  String? bingeGroup,
}) => VideoSource(
  url: url,
  quality: quality,
  label: label,
  bingeGroup: bingeGroup,
);

void main() {
  late Directory dir;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('last_source');
    Hive.init(dir.path);
    await Hive.openBox(LastSource.boxName);
  });

  tearDown(() async {
    await Hive.deleteFromDisk();
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  });

  test('key joins the provider and the show id', () {
    expect(LastSource.key('ani', '/show/1'), 'ani|/show/1');
  });

  test('a title never played has no memory', () {
    expect(LastSource.find(const [], titleKey: 'ani|/1'), isNull);
    expect(LastSource.of('ani|/1'), isNull);
  });

  test('remember then find returns the very stream', () async {
    await LastSource.remember(
      titleKey: 'ani|/1',
      source: src('https://a/1.m3u8', quality: '1080p'),
    );
    final sources = [
      src('https://b/2.m3u8', quality: '2160p'),
      src('https://a/1.m3u8', quality: '1080p'),
    ];
    expect(LastSource.find(sources, titleKey: 'ani|/1')?.url, 'https://a/1.m3u8');
  });

  test('the newest play of a title wins', () async {
    await LastSource.remember(titleKey: 'm|/2', source: src('https://a/1'));
    await LastSource.remember(titleKey: 'm|/2', source: src('https://a/2'));
    expect(LastSource.of('m|/2')?.url, 'https://a/2');
  });

  test('a re-worded release is found by its binge group', () async {
    await LastSource.remember(
      titleKey: 'ani|/3',
      source: src('https://old/1', quality: '1080p', bingeGroup: 'rel'),
    );
    final sources = [
      src('https://new/9', quality: '720p'),
      src('https://new/7', quality: '1080p', bingeGroup: 'rel'),
    ];
    expect(LastSource.find(sources, titleKey: 'ani|/3')?.url, 'https://new/7');
  });

  test('a relabelled stream is found by label and quality', () async {
    await LastSource.remember(
      titleKey: 'ani|/4',
      source: src('https://old/1', quality: '1080p', label: 'MegaPlay FSL'),
    );
    final sources = [
      src('https://new/1', quality: '720p', label: 'MegaPlay FSL'),
      src('https://new/2', quality: '1080p', label: 'MegaPlay FSL'),
    ];
    expect(LastSource.find(sources, titleKey: 'ani|/4')?.url, 'https://new/2');
  });

  test('same quality alone is enough when everything else moved', () async {
    await LastSource.remember(
      titleKey: 'ani|/5',
      source: src('https://old/1', quality: '720p'),
    );
    final sources = [
      src('https://new/1', quality: '1080p'),
      src('https://new/2', quality: '720p'),
    ];
    expect(LastSource.find(sources, titleKey: 'ani|/5')?.url, 'https://new/2');
  });

  test('nothing matches when the provider dropped every clue', () async {
    await LastSource.remember(
      titleKey: 'ani|/6',
      source: src('https://old/1', quality: '1080p'),
    );
    final sources = [src('https://new/1', quality: '480p')];
    expect(LastSource.find(sources, titleKey: 'ani|/6'), isNull);
  });

  test('only the oldest titles fall out past the cap', () async {
    for (var i = 0; i < LastSource.most + 5; i++) {
      await LastSource.remember(titleKey: 's|$i', source: src('u/$i'));
    }
    expect(LastSource.of('s|0'), isNull);
    expect(LastSource.of('s|${LastSource.most + 4}'), isNotNull);
  });
}
