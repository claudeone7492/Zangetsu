import 'package:flutter_test/flutter_test.dart';
import 'package:watch_app/features/player/ads/in_house_ads.dart';

/// The rules are the only part of the ad feature that can be pinned without a
/// decoder, and the part a viewer notices when it is wrong.
void main() {
  const film = Duration(minutes: 100);
  const quarter = AdSlot('film-quarter', .25);
  const threeQuarter = AdSlot('film-three-quarter', .75);
  const middle = AdSlot('episode-middle', .5);

  InHouseAdTracker tracker({
    bool enabled = true,
    Duration filmMin = const Duration(minutes: 20),
    Duration episodeMin = const Duration(minutes: 40),
    Duration landWindow = const Duration(seconds: 3),
    Duration maxStep = const Duration(seconds: 15),
    bool skipForSubscribers = false,
  }) => InHouseAdTracker(
    config: InHouseAdConfig(
      enabled: enabled,
      filmMinRuntime: filmMin,
      episodeMinRuntime: episodeMin,
      landWindow: landWindow,
      maxStep: maxStep,
      skipForSubscribers: skipForSubscribers,
    ),
  );

  AdSlot? tick(
    InHouseAdTracker t,
    Duration position,
    Duration runtime, {
    AdContentKind kind = AdContentKind.film,
    bool entitled = false,
  }) => t.tick(position, runtime, kind: kind, entitled: entitled);

  group('films', () {
    test('fire at a quarter and three quarters', () {
      final t = tracker();
      expect(tick(t, const Duration(minutes: 24), film), isNull);
      expect(tick(t, const Duration(minutes: 25), film), quarter);
      expect(tick(t, const Duration(minutes: 74), film), isNull);
      expect(tick(t, const Duration(minutes: 75), film), threeQuarter);
    });

    test('a 10s fast-forward over the mark still fires', () {
      final t = tracker();
      tick(t, const Duration(minutes: 24, seconds: 50), film);
      expect(tick(t, const Duration(minutes: 25), film), quarter);
    });

    test('a scrub clean over the mark does not fire', () {
      final t = tracker();
      tick(t, const Duration(minutes: 10), film);
      expect(tick(t, const Duration(minutes: 30), film), isNull);
    });

    test('seeking onto the mark fires even from across the film', () {
      final t = tracker();
      tick(t, const Duration(minutes: 10), film);
      tick(t, const Duration(minutes: 30), film);
      expect(tick(t, const Duration(minutes: 25), film), quarter);
    });

    test('never fire the same mark twice', () {
      final t = tracker();
      expect(tick(t, const Duration(minutes: 25), film), quarter);
      for (var m = 26; m < 40; m++) {
        expect(tick(t, Duration(minutes: m), film), isNull);
      }
    });

    test('a 12 minute short gets nothing', () {
      final t = tracker();
      const short = Duration(minutes: 12);
      expect(tick(t, const Duration(minutes: 3), short), isNull);
      expect(tick(t, const Duration(minutes: 9), short), isNull);
    });
  });

  group('episodes', () {
    const episode = Duration(minutes: 24);
    const longEpisode = Duration(minutes: 45);

    test('a 24 minute episode gets no break at all', () {
      final t = tracker();
      for (var m = 1; m < 24; m++) {
        expect(
          tick(t, Duration(minutes: m), episode, kind: AdContentKind.episode),
          isNull,
          reason: 'a break at minute $m of a sitcom-length episode',
        );
      }
    });

    test('a 45 minute episode gets one break in the middle', () {
      final t = tracker();
      expect(
        tick(
          t,
          const Duration(minutes: 22),
          longEpisode,
          kind: AdContentKind.episode,
        ),
        isNull,
      );
      expect(
        tick(
          t,
          const Duration(minutes: 22, seconds: 30),
          longEpisode,
          kind: AdContentKind.episode,
        ),
        middle,
      );
      expect(
        tick(
          t,
          const Duration(minutes: 34),
          longEpisode,
          kind: AdContentKind.episode,
        ),
        isNull,
        reason: 'an episode earns one break, not two',
      );
    });

    test('a film-length runtime still only earns one break as an episode', () {
      final t = tracker();
      expect(
        tick(t, const Duration(minutes: 25), film, kind: AdContentKind.episode),
        isNull,
        reason: '25% is a film slot, not an episode slot',
      );
      expect(
        tick(t, const Duration(minutes: 50), film, kind: AdContentKind.episode),
        middle,
      );
      expect(
        tick(t, const Duration(minutes: 75), film, kind: AdContentKind.episode),
        isNull,
      );
    });
  });

  group('binge', () {
    test('the next episode starts clean after a reset', () {
      final t = tracker();
      const long = Duration(minutes: 45);
      expect(
        tick(t, const Duration(minutes: 22, seconds: 30), long, kind: AdContentKind.episode),
        middle,
      );
      // Episode two loads into the same screen and starts from zero.
      t.reset();
      expect(
        tick(
          t,
          const Duration(seconds: 2),
          long,
          kind: AdContentKind.episode,
        ),
        isNull,
      );
      expect(
        tick(t, const Duration(minutes: 22, seconds: 30), long, kind: AdContentKind.episode),
        middle,
        reason: 'without the reset, episode two would inherit episode one',
      );
    });
  });

  group('guards', () {
    test('subscribers are skipped only when configured', () {
      expect(
        tick(tracker(), const Duration(minutes: 25), film, entitled: true),
        quarter,
        reason: 'the experiment build lets entitled viewers see it',
      );
      expect(
        tick(
          tracker(skipForSubscribers: true),
          const Duration(minutes: 25),
          film,
          entitled: true,
        ),
        isNull,
      );
    });

    test('a disabled config is inert', () {
      final t = tracker(enabled: false);
      expect(tick(t, const Duration(minutes: 25), film), isNull);
    });

    test('an unknown runtime cannot place a break', () {
      final t = tracker();
      expect(tick(t, Duration.zero, Duration.zero), isNull);
      expect(tick(t, const Duration(minutes: 25), Duration.zero), isNull);
    });

    test('holding suppresses a break while one is on screen', () {
      final t = tracker();
      t.hold();
      expect(tick(t, const Duration(minutes: 25), film), isNull);
      t.release();
      expect(tick(t, const Duration(minutes: 25), film), quarter);
    });
  });
}
