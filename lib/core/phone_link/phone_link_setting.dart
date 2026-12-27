import 'dart:convert';

/// What kind of control the phone should draw for a setting.
enum PhoneLinkKind { toggle, number, choice }

/// Thrown when a phone sends a value the setting cannot hold.
class PhoneLinkValueError implements Exception {
  const PhoneLinkValueError(this.message);

  final String message;

  @override
  String toString() => message;
}

/// One setting a phone may change, with the code that reads and writes it.
///
/// The phone never names a storage key or a method: it sends an id from the
/// registry, and the closures bound here are the only path to the value. A page
/// that invents an id gets nothing, and a value is normalised before it reaches
/// the store, so a slider dragged past its end or a form field full of junk
/// cannot write anything but a legal value.
class PhoneLinkSetting {
  const PhoneLinkSetting({
    required this.id,
    required this.label,
    required this.kind,
    required this.read,
    required this.write,
    this.min,
    this.max,
    this.step,
    this.choices = const [],
    this.hint = '',
  });

  final String id;
  final String label;
  final PhoneLinkKind kind;
  final String Function() read;
  final Future<void> Function(String value) write;

  /// Bounds for [PhoneLinkKind.number]. Absent means unbounded.
  final double? min;
  final double? max;
  final double? step;

  /// The allowed values for [PhoneLinkKind.choice].
  final List<String> choices;

  /// A shorter word for the value, when the stored form is not the one to show.
  final String hint;

  /// [raw] in the form this setting stores it, or [PhoneLinkValueError].
  String normalise(Object? raw) {
    final text = '${raw ?? ''}'.trim();
    switch (kind) {
      case PhoneLinkKind.toggle:
        final lower = text.toLowerCase();
        if (lower == 'true' || lower == '1' || lower == 'on') return 'true';
        if (lower == 'false' || lower == '0' || lower == 'off') return 'false';
        throw const PhoneLinkValueError('a switch takes true or false');

      case PhoneLinkKind.number:
        final value = double.tryParse(text);
        if (value == null || value.isNaN || value.isInfinite) {
          throw const PhoneLinkValueError('a number is expected');
        }
        var held = value;
        if (min != null && held < min!) held = min!;
        if (max != null && held > max!) held = max!;
        if (step != null && step! > 0) {
          held = (held / step!).round() * step!;
          if (max != null && held > max!) held = max!;
          if (min != null && held < min!) held = min!;
        }
        return _trim(held);

      case PhoneLinkKind.choice:
        if (!choices.contains(text)) {
          throw const PhoneLinkValueError('not one of the choices offered');
        }
        return text;
    }
  }

  /// The stored value as a string.
  String current() => read();

  /// The setting, its current value and how to draw it.
  Map<String, Object?> toJson() => {
    'id': id,
    'label': label,
    'kind': kind.name,
    'value': current(),
    if (min != null) 'min': min,
    if (max != null) 'max': max,
    if (step != null) 'step': step,
    if (choices.isNotEmpty) 'choices': choices,
    if (hint.isNotEmpty) 'hint': hint,
  };

  static String _trim(double value) {
    if (value == value.roundToDouble() && value.abs() < 1e15) {
      return value.toInt().toString();
    }
    return value.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '');
  }
}

/// A device's settings as one portable map, for copying a setup over the wire.
class PhoneLinkBundle {
  const PhoneLinkBundle({
    required this.device,
    required this.savedAt,
    required this.values,
    this.version = 1,
  });

  final String device;
  final DateTime savedAt;
  final Map<String, String> values;
  final int version;

  static PhoneLinkBundle of(
    String device,
    List<PhoneLinkSetting> settings, {
    DateTime? at,
  }) => PhoneLinkBundle(
    device: device,
    savedAt: at ?? DateTime.now(),
    values: {for (final s in settings) s.id: s.current()},
  );

  Map<String, Object?> toJson() => {
    'version': version,
    'device': device,
    'savedAt': savedAt.millisecondsSinceEpoch,
    'values': values,
  };

  String encode() => jsonEncode(toJson());

  /// Anything that is not a bundle of the shape above is refused, rather than
  /// half-applied.
  static PhoneLinkBundle? tryParse(Object? raw) {
    Object? decoded = raw;
    if (raw is String) {
      try {
        decoded = jsonDecode(raw);
      } catch (_) {
        return null;
      }
    }
    if (decoded is! Map) return null;
    final values = decoded['values'];
    if (values is! Map) return null;
    final held = <String, String>{};
    for (final entry in values.entries) {
      final key = '${entry.key}';
      final value = entry.value;
      if (key.isEmpty || value is Map || value is List) continue;
      held[key] = '${value ?? ''}';
    }
    return PhoneLinkBundle(
      device: '${decoded['device'] ?? 'Another device'}',
      savedAt: DateTime.fromMillisecondsSinceEpoch(
        (decoded['savedAt'] as num?)?.toInt() ?? 0,
      ),
      values: held,
      version: (decoded['version'] as num?)?.toInt() ?? 1,
    );
  }

  /// Writes every value this device understands, skipping the rest, and reports
  /// how many landed. A value the setting refuses is skipped too: a copy from a
  /// newer build must not stop because one knob outgrew its range.
  Future<int> applyTo(List<PhoneLinkSetting> settings) async {
    final byId = {for (final s in settings) s.id: s};
    var applied = 0;
    for (final entry in values.entries) {
      final setting = byId[entry.key];
      if (setting == null) continue;
      try {
        await setting.write(setting.normalise(entry.value));
        applied++;
      } on PhoneLinkValueError {
        continue;
      }
    }
    return applied;
  }
}
