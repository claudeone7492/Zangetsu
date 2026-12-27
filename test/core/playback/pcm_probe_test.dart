import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:watch_app/core/playback/pcm_probe.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel(PcmProbe.channelName);
  final probe = const PcmProbe(isSupported: true);

  void answer(Future<Object?> Function(MethodCall call) handler) {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, handler);
  }

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  test('little-endian 16-bit samples come back as floats in range', () async {
    final bytes = Int16List.fromList([
      0,
      16384,
      -32768,
      32767,
    ]).buffer.asUint8List();
    MethodCall? seen;
    answer((call) async {
      seen = call;
      return bytes;
    });

    final chunk = await probe.decode(
      source: 'https://example.test/film.mkv',
      headers: {'Authorization': 'Bearer x'},
      from: const Duration(minutes: 2),
      length: const Duration(seconds: 45),
    );

    expect(chunk, isNotNull);
    expect(chunk!.startSeconds, 120);
    expect(chunk.samples, [0, 0.5, -1, closeTo(1, 0.001)]);
    expect(seen!.arguments, {
      'source': 'https://example.test/film.mkv',
      'startMs': 120000,
      'seconds': 45.0,
      'headers': {'Authorization': 'Bearer x'},
    });
  });

  test('no headers is no headers, not an empty map', () async {
    MethodCall? seen;
    answer((call) async {
      seen = call;
      return Int16List(10).buffer.asUint8List();
    });

    await probe.decode(source: '/sdcard/film.mp4', from: Duration.zero);

    expect((seen!.arguments as Map).containsKey('headers'), isFalse);
  });

  test('a codec the device cannot read is null, not an error', () async {
    answer((call) async => null);

    expect(
      await probe.decode(source: '/sdcard/film.mkv', from: Duration.zero),
      isNull,
    );
  });

  test('a platform failure is null too: it is not worth a crash', () async {
    answer((call) async => throw PlatformException(code: 'decode_failed'));

    expect(
      await probe.decode(source: '/sdcard/film.mkv', from: Duration.zero),
      isNull,
    );
  });

  test('a missing plugin (desktop, tests) is null', () async {
    answer((call) async => throw MissingPluginException());

    expect(
      await probe.decode(source: '/sdcard/film.mkv', from: Duration.zero),
      isNull,
    );
  });

  test('nothing is asked of a platform with no decoder', () async {
    var asked = false;
    answer((call) async {
      asked = true;
      return null;
    });
    const off = PcmProbe(isSupported: false);

    expect(off.supported, isFalse);
    expect(
      await off.decode(source: '/sdcard/film.mkv', from: Duration.zero),
      isNull,
    );
    expect(asked, isFalse);
  });
}
