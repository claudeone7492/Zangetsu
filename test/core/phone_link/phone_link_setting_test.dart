import 'package:flutter_test/flutter_test.dart';
import 'package:watch_app/core/phone_link/phone_link_setting.dart';

PhoneLinkSetting _toggle(
  String id,
  bool Function() read,
  void Function(String) write,
) => PhoneLinkSetting(
  id: id,
  label: id,
  kind: PhoneLinkKind.toggle,
  read: () => '${read()}',
  write: (v) async => write(v),
);

PhoneLinkSetting _number(
  String id,
  double Function() read,
  void Function(double) write, {
  double? min,
  double? max,
  double? step,
}) => PhoneLinkSetting(
  id: id,
  label: id,
  kind: PhoneLinkKind.number,
  min: min,
  max: max,
  step: step,
  read: () => '${read()}',
  write: (v) async => write(double.parse(v)),
);

PhoneLinkSetting _choice(
  String id,
  String Function() read,
  void Function(String) write,
  List<String> choices,
) => PhoneLinkSetting(
  id: id,
  label: id,
  kind: PhoneLinkKind.choice,
  choices: choices,
  read: read,
  write: (v) async => write(v),
);

void main() {
  group('a value is normalised before it is stored', () {
    test('switches take what a browser sends, and nothing else', () {
      final setting = _toggle('a', () => false, (_) {});
      expect(setting.normalise(true), 'true');
      expect(setting.normalise('TRUE'), 'true');
      expect(setting.normalise('1'), 'true');
      expect(setting.normalise('off'), 'false');
      expect(
        () => setting.normalise('maybe'),
        throwsA(isA<PhoneLinkValueError>()),
      );
      expect(() => setting.normalise(null), throwsA(isA<PhoneLinkValueError>()));
    });

    test('numbers are clamped and snapped to their step', () {
      final setting = _number(
        'a',
        () => 1,
        (_) {},
        min: 0.5,
        max: 2,
        step: 0.05,
      );
      expect(setting.normalise('9'), '2');
      expect(setting.normalise('-4'), '0.5');
      expect(setting.normalise('1.234'), '1.25');
      expect(setting.normalise('1.00'), '1');
      expect(
        () => setting.normalise('loud'),
        throwsA(isA<PhoneLinkValueError>()),
      );
      expect(
        () => setting.normalise('NaN'),
        throwsA(isA<PhoneLinkValueError>()),
      );
    });

    test('a choice outside the list is refused', () {
      final setting = _choice('a', () => 'auto', (_) {}, ['auto', '720p']);
      expect(setting.normalise('720p'), '720p');
      expect(
        () => setting.normalise('2160p'),
        throwsA(isA<PhoneLinkValueError>()),
      );
      expect(() => setting.normalise(''), throwsA(isA<PhoneLinkValueError>()));
    });
  });

  group('the settings JSON a phone draws', () {
    test('carries the bounds and choices the control needs', () {
      final number = _number(
        'size',
        () => 1.0,
        (_) {},
        min: 0.5,
        max: 2,
        step: 0.05,
      );
      expect(number.toJson(), {
        'id': 'size',
        'label': 'size',
        'kind': 'number',
        'value': '1.0',
        'min': 0.5,
        'max': 2.0,
        'step': 0.05,
      });

      final choice = _choice('q', () => 'auto', (_) {}, ['auto', '720p']);
      expect(choice.toJson()['choices'], ['auto', '720p']);
      expect(choice.toJson().containsKey('min'), isFalse);
    });
  });

  group('a bundle', () {
    test('round-trips through JSON', () {
      var amoled = false;
      final settings = [
        _toggle('theme.amoled', () => amoled, (v) => amoled = v == 'true'),
      ];
      final bundle = PhoneLinkBundle.of('TV', settings);
      final back = PhoneLinkBundle.tryParse(bundle.encode())!;
      expect(back.device, 'TV');
      expect(back.values, {'theme.amoled': 'false'});
    });

    test('applies what this device knows, clamped to what it accepts', () async {
      var amoled = false;
      var size = 1.0;
      final settings = [
        _toggle('theme.amoled', () => amoled, (v) => amoled = v == 'true'),
        _number(
          'subtitle',
          () => size,
          (v) => size = v,
          min: 0.5,
          max: 2,
          step: 0.05,
        ),
      ];
      final other = PhoneLinkBundle.tryParse({
        'version': 1,
        'device': 'Phone',
        'values': {
          'theme.amoled': 'true',
          'subtitle': '9',
          'aKnobThisBuildNeverHad': 'x',
        },
      })!;

      expect(await other.applyTo(settings), 2);
      expect(amoled, isTrue);
      expect(size, 2);
    });

    test('a value the setting refuses is skipped, not fatal', () async {
      var mode = 'auto';
      final settings = [
        _choice('q', () => mode, (v) => mode = v, ['auto', '720p']),
      ];
      final bundle = PhoneLinkBundle.tryParse({
        'values': {'q': '2160p'},
      })!;
      expect(await bundle.applyTo(settings), 0);
      expect(mode, 'auto');
    });

    test('junk is refused rather than half-read', () {
      expect(PhoneLinkBundle.tryParse('not json'), isNull);
      expect(PhoneLinkBundle.tryParse({'device': 'x'}), isNull);
      expect(PhoneLinkBundle.tryParse({'values': [1, 2, 3]}), isNull);
      final tolerated = PhoneLinkBundle.tryParse({
        'values': {'a': null, 'b': 12, 'c': {'nested': true}},
      })!;
      expect(tolerated.values, {'a': '', 'b': '12'});
    });
  });
}
