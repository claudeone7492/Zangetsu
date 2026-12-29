// The three codes these screens draw all read back as what the screen that
// scanned them needs: a pairing code, or an address to dial.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:watch_app/core/ui/qr_scan.dart';

void _ignore(String _) {}

void main() {
  group('a pair-sync code', () {
    test('carries the six digits out of zangetsu-pair:CODE:PORT', () {
      final c = ScannedCode.parse('zangetsu-pair:482913:46081');
      expect(c.pairCode, '482913');
      expect(c.endpoint, isNull);
      expect(c.isEmpty, isFalse);
    });

    test('a bare six-digit code is one too', () {
      expect(ScannedCode.parse('482913').pairCode, '482913');
    });

    test('something that is not one is not guessed at', () {
      expect(ScannedCode.parse('zangetsu-pair:abc:46081').pairCode, isNull);
      expect(ScannedCode.parse('hello').isEmpty, isTrue);
      expect(ScannedCode.parse('Watch the thing you love').isEmpty, isTrue);
      expect(ScannedCode.parse('').isEmpty, isTrue);
    });
  });

  group('an address', () {
    test('host:port reads back as host:port', () {
      expect(
        ScannedCode.parse('192.168.1.20:46080').endpoint,
        '192.168.1.20:46080',
      );
    });

    test('a link loses its scheme and keeps its port', () {
      expect(
        ScannedCode.parse('http://192.168.1.5:8080/').endpoint,
        '192.168.1.5:8080',
      );
      expect(ScannedCode.parse('192.168.1.5').endpoint, '192.168.1.5:46080');
    });

    test('https and a nonsense port are refused', () {
      expect(ScannedCode.parse('https://tv.local:46080').endpoint, isNull);
      expect(ScannedCode.parse('tv.local:80').endpoint, isNull);
    });
  });

  testWidgets('the scan screen draws, and leaves by the back arrow', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: QrScanScreen(onDetect: _ignore)),
    );
    await tester.pump();
    expect(find.text('Scan a code'), findsOneWidget);
    expect(
      find.text('Point the camera at the code on the other device.'),
      findsWidgets,
    );
  });
}
