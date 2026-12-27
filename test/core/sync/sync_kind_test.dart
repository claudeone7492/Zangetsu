import 'package:flutter_test/flutter_test.dart';
import 'package:watch_app/core/sync/sync_kind.dart';

void main() {
  group('three-way merge', () {
    test('an untouched key follows the account', () {
      final out = threeWayMerge(
        {'a': 1, 'b': 2},
        {'a': 1, 'b': 2},
        {'a': 1, 'b': 9},
      );

      expect(out.values, {'a': 1, 'b': 9});
      expect(out.pulled, 1);
      expect(out.conflicts, 0);
    });

    test('a key changed here is kept and marked pushed', () {
      final out = threeWayMerge(
        {'a': 1},
        {'a': 2},
        {'a': 1},
      );

      expect(out.values['a'], 2);
      expect(out.pushed, 1);
    });

    test('both sides moving keeps this device and counts a conflict', () {
      final out = threeWayMerge(
        {'a': 1},
        {'a': 2},
        {'a': 3},
      );

      expect(out.values['a'], 2);
      expect(out.conflicts, 1);
      expect(out.merged, 1);
    });

    test('the same edit on both sides is not a conflict', () {
      final out = threeWayMerge(
        {'a': 1},
        {'a': 2},
        {'a': 2},
      );

      expect(out.values['a'], 2);
      expect(out.conflicts, 0);
      expect(out.touched, 0);
    });

    test('a key added on the other side arrives', () {
      final out = threeWayMerge({}, {}, {'new': 'x'});

      expect(out.values, {'new': 'x'});
      expect(out.pulled, 1);
    });

    test('a key removed there is removed here', () {
      final out = threeWayMerge(
        {'gone': 1},
        {'gone': 1},
        {},
      );

      expect(out.values.containsKey('gone'), isFalse);
      expect(out.pulled, 1);
    });

    test('a key removed here is removed there', () {
      final out = threeWayMerge(
        {'gone': 1},
        {},
        {'gone': 1},
      );

      expect(out.values.containsKey('gone'), isFalse);
      expect(out.pushed, 1);
    });

    test('nested values compare by content, not identity', () {
      final out = threeWayMerge(
        {
          'm': {'x': 1, 'list': [1, 2]},
        },
        {
          'm': {'x': 1, 'list': [1, 2]},
        },
        {
          'm': {'x': 1, 'list': [1, 2]},
        },
      );

      expect(out.touched, 0);
    });

    test('a first sync with nothing stored anywhere changes nothing', () {
      final out = threeWayMerge({}, {}, {});

      expect(out.values, isEmpty);
      expect(out.touched, 0);
    });
  });
}
