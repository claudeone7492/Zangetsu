import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// `tool/gen_l10n.py` rewrites the ARBs from a hand-kept catalog that does not
/// carry every key. Run once, it dropped 2077 of 2410 English keys and exited 0.
/// These tests run the real script in a throwaway tree.
void main() {
  final python = Process.runSync('python3', ['--version']);
  final havePython = python.exitCode == 0;

  late Directory tmp;

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('gen_l10n_');
    Directory('${tmp.path}/tool').createSync();
    Directory('${tmp.path}/lib/l10n').createSync(recursive: true);
    File('tool/gen_l10n.py').copySync('${tmp.path}/tool/gen_l10n.py');
  });

  tearDown(() => tmp.deleteSync(recursive: true));

  File arbFile() => File('${tmp.path}/lib/l10n/app_en.arb');

  void plantArb(Map<String, String> keys) => arbFile().writeAsStringSync(
    const JsonEncoder.withIndent('  ').convert({'@@locale': 'en', ...keys}),
  );

  int keysInArb() => (jsonDecode(arbFile().readAsStringSync()) as Map)
      .keys
      .where((k) => !k.startsWith('@'))
      .length;

  test('a run that would lose keys refuses and writes nothing', () {
    plantArb({
      'cancel': 'Cancel',
      'aKeyTheCatalogDoesNotKnow': 'kept by hand',
      'anotherOldKey': 'kept by hand',
    });

    final run = Process.runSync('python3', ['tool/gen_l10n.py'], workingDirectory: tmp.path);

    expect(run.exitCode, 2);
    expect('${run.stderr}', contains('keys are not in the catalog'));
    expect('${run.stderr}', contains('aKeyTheCatalogDoesNotKnow'));
    expect(keysInArb(), 3, reason: 'the file must be untouched');
  });

  test('--allow-loss is the way to say it is intended', () {
    plantArb({'cancel': 'Cancel', 'aKeyTheCatalogDoesNotKnow': 'kept by hand'});

    final run = Process.runSync(
      'python3',
      ['tool/gen_l10n.py', '--allow-loss'],
      workingDirectory: tmp.path,
    );

    expect(run.exitCode, 0);
    expect(keysInArb(), greaterThan(100), reason: 'the catalog was written');
    final keys = (jsonDecode(arbFile().readAsStringSync()) as Map).keys;
    expect(keys, isNot(contains('aKeyTheCatalogDoesNotKnow')));
  }, skip: havePython ? false : 'python3 is not on PATH');

  test('a run with nothing to lose writes as before', () {
    plantArb({'cancel': 'Cancel'});

    final run = Process.runSync('python3', ['tool/gen_l10n.py'], workingDirectory: tmp.path);

    expect(run.exitCode, 0);
    expect(keysInArb(), greaterThan(100));
  }, skip: havePython ? false : 'python3 is not on PATH');
}
