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
    Duration landWindow = const Duration(seconds: 3),
    Duration maxStep = const Duration(seconds: 15),
    bool skipForSubscribers = false,
  }) => InHouseAdTracker(
    config: InHouseAdConfig(
      enabled: enabled,
      breaks: breaks,
      minRuntime: minRuntime,
      landWindow: landWindow,
      maxStep: maxStep,
      skipForSubscribers: skipForSubscribers,
    ),
  );

  test('fires when playback crosses the quarter', () {
    final t = tracker();
    expect(t.tick(const Duration(minutes: 24), film, entitled: false), isNull);
    expect(t.tick(const Duration(minutes: 25), film, entitled: false), adBreak);
  });

  test('fires when a 10s fast-forward steps over the quarter', () {
    final t = tracker();
    t.tick(const Duration(minutes: 24, seconds: 50), film, entitled: false);
    expect(
      t.tick(const Duration(minutes: 25), film, entitled: false),
      adBreak,
      reason: 'a fast-forward step is still a crossing',
    );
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

  test('a scrub clean over the quarter does not fire', () {
    final t = tracker();
    expect(t.tick(const Duration(minutes: 10), film, entitled: false), isNull);
    expect(t.tick(const Duration(minutes: 30), film, entitled: false), isNull);
  });

  test('seeking onto the mark fires even from across the film', () {
    final t = tracker();
    expect(t.tick(const Duration(minutes: 10), film, entitled: false), isNull);
    expect(t.tick(const Duration(minutes: 30), film, entitled: false), isNull);
    expect(
      t.tick(const Duration(minutes: 25), film, entitled: false),
      adBreak,
      reason: 'arriving at the mark on purpose must still pay off',
    );
  });

  test('still fires the late break after the early one was scrubbed over', () {
    final t = tracker();
    expect(t.tick(const Duration(minutes: 30), film, entitled: false), isNull);
    expect(t.tick(const Duration(minutes: 75), film, entitled: false), late);
  });

  test('subscribers are skipped only when the config says so', () {
    expect(
      tracker().tick(const Duration(minutes: 25), film, entitled: true),
      adBreak,
      reason: 'the experiment build lets entitled viewers see it',
    );
    expect(
      tracker(
        skipForSubscribers: true,
      ).tick(const Duration(minutes: 25), film, entitled: true),
      isNull,
    );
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
