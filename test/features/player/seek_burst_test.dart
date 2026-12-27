// A run of skips as the video engine gets it (features/player/seek_burst.dart).
// Testers on Android phones and TVs: "if you skip too much or fast forward multiple times, and
// same with rewind, the player gets stuck at a black screen". Every press was its own exact
// seek: a decoder flush, a released AudioTrack (Media3), a cancelled piece at the relay, and on
// an mpv fMP4 stream a whole reopen. Now:
//  - a burst of skips reaches the engine as one seek in flight, the newest target winning (the
//    first press at once, so a single skip stays instant; the rest as one seek to where they
//    ended, once they pause and the first has landed);
//  - the bar shows the target at once (the page holds it; here: the target the presses sum to);
//  - the frozen-picture watch stays quiet while the engine loads, and brings a picture a seek
//    left stuck back: sought again just before the spot, then opened again there, then left.
// Timers run on the test's clock (testWidgets), so nothing here waits for real.
import 'package:flutter_test/flutter_test.dart';
import 'package:watch_app/features/player/seek_burst.dart';

void main() {
  const step = Duration(seconds: 10);
  const from = Duration(seconds: 100);

  group('SeekBurst', () {
    testWidgets('a burst of 10 skips: the first at once, then one seek to the summed target', (t) async {
      final sent = <Duration>[];
      final burst = SeekBurst(sent.add);
      var bar = from; // the page's bar: each press goes on from where it shows
      for (var i = 0; i < 10; i++) {
        bar += step;
        burst.request(bar);
        await t.pump(const Duration(milliseconds: 120));
      }
      expect(bar, const Duration(seconds: 200), reason: 'the bar is on the summed target at once');
      expect(sent, [const Duration(seconds: 110)], reason: 'the nine presses after the first only move the target');
      expect(burst.pending, const Duration(seconds: 200));
      burst.landed(); // the engine showed its first frame at 110 s
      await t.pump(const Duration(milliseconds: 600));
      expect(sent, [const Duration(seconds: 110), const Duration(seconds: 200)]);
      expect(sent.where((s) => s == const Duration(seconds: 200)), hasLength(1), reason: 'one seek with the summed target');
      burst.landed();
      await t.pump(const Duration(seconds: 5));
      expect(sent, hasLength(2), reason: 'nothing after it');
      burst.cancel();
    });

    testWidgets("a TV remote's Right held for 3 s (a key repeat every 50 ms): two seeks, not sixty", (t) async {
      final sent = <Duration>[];
      final burst = SeekBurst(sent.add);
      var bar = from;
      for (var i = 0; i < 60; i++) {
        bar += step;
        burst.request(bar);
        await t.pump(const Duration(milliseconds: 50));
      }
      expect(sent, [const Duration(seconds: 110)]);
      // let go; the first seek never says it landed: the next goes after 3 s anyway
      await t.pump(const Duration(seconds: 3));
      expect(sent, [const Duration(seconds: 110), bar]);
      burst.cancel();
    });

    testWidgets('a single skip goes at once; one a second after a landed one goes at once too', (t) async {
      final sent = <Duration>[];
      final burst = SeekBurst(sent.add);
      burst.request(const Duration(seconds: 110));
      expect(sent, [const Duration(seconds: 110)], reason: 'no waiting for a skip on its own');
      await t.pump(const Duration(milliseconds: 300));
      burst.landed();
      await t.pump(const Duration(milliseconds: 700));
      burst.request(const Duration(seconds: 120));
      expect(sent, [const Duration(seconds: 110), const Duration(seconds: 120)]);
      burst.cancel();
    });

    testWidgets('never two in flight: the next waits for the first frame of the one before (or 3 s)', (t) async {
      final sent = <Duration>[];
      final burst = SeekBurst(sent.add);
      burst.request(const Duration(seconds: 110));
      await t.pump(const Duration(seconds: 1));
      burst.request(const Duration(seconds: 120));
      await t.pump(const Duration(milliseconds: 600));
      expect(sent, [const Duration(seconds: 110)], reason: 'the first is still on its way');
      burst.landed();
      expect(sent, [const Duration(seconds: 110), const Duration(seconds: 120)]);
      burst.cancel();
    });

    testWidgets('presses that come back to where the engine went send nothing more; a new video drops what waits', (t) async {
      final sent = <Duration>[];
      final burst = SeekBurst(sent.add);
      burst.request(const Duration(seconds: 110));
      burst.request(const Duration(seconds: 120));
      burst.request(const Duration(seconds: 110));
      burst.landed();
      await t.pump(const Duration(seconds: 1));
      expect(sent, [const Duration(seconds: 110)]);
      burst.request(const Duration(seconds: 300));
      burst.request(const Duration(seconds: 310));
      burst.cancel();
      await t.pump(const Duration(seconds: 4));
      expect(sent, [const Duration(seconds: 110), const Duration(seconds: 300)]);
    });
  });
}
