// The promo card is a piece of the layout — Home puts one under the Play and
// Download buttons on every title, at whatever width the device has. Its
// "PROMOTED" chip and CTA are fixed-ish chrome, so the narrowest phones are
// where it would paint the yellow-and-black overflow stripes.
//
// Widths here are the CONTENT width (the card is pumped with no margin), and
// the test font draws every glyph one em wide, i.e. roughly twice what a real
// font measures — so these cases are stricter than any shipping device.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:watch_app/features/player/ads/ad_placements.dart';
import 'package:watch_app/features/player/ads/promo_card.dart';

void main() {
  for (final width in [320.0, 288.0, 256.0, 200.0, 160.0]) {
    for (final dense in [false, true]) {
      testWidgets('PromoCard lays out at ${width}dp (dense=$dense)', (
        tester,
      ) async {
        tester.view.physicalSize = Size(width, 800);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: PromoCard(
                promo: AdCatalogue.pick(0),
                dense: dense,
                margin: EdgeInsets.zero,
              ),
            ),
          ),
        );

        expect(tester.takeException(), isNull);
        expect(find.text('PROMOTED'), findsOneWidget);
        expect(find.text(AdCatalogue.pick(0).cta), findsOneWidget);
      });
    }
  }
}
