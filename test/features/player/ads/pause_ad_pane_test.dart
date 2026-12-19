import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:watch_app/features/player/ads/pause_ad_pane.dart';

void main() {
  group('pauseAdSize', () {
    test('stays portrait, matching the creative', () {
      for (final surface in const [
        Size(2400, 1080),
        Size(1080, 2400),
        Size(400, 225),
        Size(800, 600),
      ]) {
        final size = pauseAdSize(surface);
        expect(size.width / size.height, closeTo(kPauseAdAspect, 0.001));
      }
    });

    test('never takes more than a third of the width', () {
      for (final surface in const [
        Size(2400, 1080),
        Size(400, 225),
        Size(360, 640),
      ]) {
        final size = pauseAdSize(surface);
        expect(size.width, lessThanOrEqualTo(surface.width * 0.34));
      }
    });

    test('fills a good part of a landscape film without swallowing it', () {
      final size = pauseAdSize(const Size(2400, 1080));
      expect(size.height, 420);
      expect(size.height, lessThan(1080 * 0.6));
    });

    test('a short portrait surface still leaves a readable pane', () {
      final size = pauseAdSize(const Size(400, 225));
      expect(size.height, greaterThanOrEqualTo(96));
    });

    test('unbounded constraints fall back instead of throwing', () {
      final size = pauseAdSize(
        const Size(double.infinity, double.infinity),
      );
      expect(size.width, greaterThan(0));
      expect(size.height, greaterThan(0));
    });
  });

  testWidgets('renders nothing when the creative cannot be unpacked', (
    tester,
  ) async {
    // No path_provider in a test, so the clip cannot be copied out — the pane
    // must vanish rather than hold a black box over the film.
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.centerRight,
            child: PauseAdPane(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(PauseAdPane), findsOneWidget);
    expect(find.text('Promoted'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
