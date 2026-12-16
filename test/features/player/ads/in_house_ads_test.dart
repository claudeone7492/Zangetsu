import 'package:flutter_test/flutter_test.dart';
import 'package:watch_app/features/player/ads/in_house_ads.dart';

/// The breaks are the one part of the ad feature that can be pinned without a
/// decoder, and the part most likely to be wrong in a way viewers notice.
void main() {
  const film = Duration(minutes: 100);
  const adBreak = AdBreak(id: 'quarter', at: 0.25);
  const late = AdBreak(id: 'three-quarter', at: 0.75);

  InHouseAdTracker tracker({
    bool enabled = true,
    List<AdBreak> breaks = const [adBreak, late],
    Duration minRuntime = const Duration(minutes: 20),
    Duration window = const Duration(seconds: 2),
    bool skipForSubscribers = true,
  }) => InHouseAdTracker(
    config: InHouseAdConfig(
      enabled: enabled,
      breaks: breaks,
      minRuntime: minRuntime,
      window: window,
      skipForSubscribers: skipForSubscribers,
    ),
  );

  test('fires once when the quarter is crossed', () {
    final t = tracker();
    expect(t.tick(const Duration(minutes: 24), film, entitled: false), isNull);
    expect(t.tick(const Duration(minutes: 25), film, entitled: false), adBreak);
  });

  test('never fires the same break twice', () {
    final t = tracker();
    expect(t.tick(const Duration(minutes: 25), film, entitled: false), adBreak);
    for (var s = 25; s < 40; s++) {
      expect(
        t.tick(Duration(minutes: s), film, entitled: false),
        isNull,
        reason: 'a second ad at $s min',
      );
    }
  });

  test('does not fire when the viewer seeks past the window', () {
    final t = tracker();
    // Scrubbed from 10 min straight to 30: no ad for skipping.
    expect(t.tick(const Duration(minutes: 10), film, entitled: false), isNull);
    expect(t.tick(const Duration(minutes: 30), film, entitled: false), isNull);
    // And it stays quiet if the film is rewound through the quarter again.
    expect(t.tick(const Duration(minutes: 25), film, entitled: false), isNull);
  });

  test('still fires the late break after the early one was skipped', () {
    final t = tracker();
    expect(t.tick(const Duration(minutes: 30), film, entitled: false), isNull);
    expect(t.tick(const Duration(minutes: 75), film, entitled: false), late);
  });

  test('subscribers never see a break', () {
    final t = tracker();
    expect(t.tick(const Duration(minutes: 25), film, entitled: true), isNull);
    expect(t.tick(const Duration(minutes: 75), film, entitled: true), isNull);
  });

  test('subscribers do see one when the config says so', () {
    final t = tracker(skipForSubscribers: false);
    expect(t.tick(const Duration(minutes: 25), film, entitled: true), adBreak);
  });

  test('short titles get no breaks at all', () {
    final t = tracker();
    const short = Duration(minutes: 12);
    expect(t.tick(const Duration(minutes: 3), short, entitled: false), isNull);
    expect(t.tick(const Duration(minutes: 9), short, entitled: false), isNull);
  });

  test('a disabled config is inert', () {
    final t = tracker(enabled: false);
    expect(t.tick(const Duration(minutes: 25), film, entitled: false), isNull);
  });

  test('an unknown runtime cannot place a break', () {
    final t = tracker();
    expect(t.tick(Duration.zero, Duration.zero, entitled: false), isNull);
    expect(
      t.tick(const Duration(minutes: 25), Duration.zero, entitled: false),
      isNull,
    );
  });

  test('holding suppresses a second break while one is on screen', () {
    final t = tracker();
    t.hold();
    expect(t.tick(const Duration(minutes: 25), film, entitled: false), isNull);
    t.release();
    expect(t.tick(const Duration(minutes: 25), film, entitled: false), adBreak);
  });

  test('reset forgets what was shown', () {
    final t = tracker();
    expect(t.tick(const Duration(minutes: 25), film, entitled: false), adBreak);
    t.reset();
    expect(t.tick(const Duration(minutes: 25), film, entitled: false), adBreak);
  });
}
