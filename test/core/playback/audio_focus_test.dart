import 'package:flutter_test/flutter_test.dart';
import 'package:watch_app/core/playback/audio_focus.dart';

void main() {
  tearDown(() async {
    // The owner is static, so each test starts from silence.
    if (AudioFocus.owner.value != null) {
      AudioFocus.release(AudioFocus.owner.value!);
      await Future<void>.delayed(Duration.zero);
    }
  });

  test('a second player pauses the first', () {
    final music = Object();
    final video = Object();
    var musicPaused = 0;
    var videoPaused = 0;

    AudioFocus.claim(music, () => musicPaused++);
    AudioFocus.claim(video, () => videoPaused++);

    expect(musicPaused, 1);
    expect(videoPaused, 0);
    expect(AudioFocus.owner.value, same(video));
  });

  test('claiming twice from the same player does not pause itself', () {
    final player = Object();
    var paused = 0;
    AudioFocus.claim(player, () => paused++);
    AudioFocus.claim(player, () => paused++);
    expect(paused, 0);
  });

  test(
    'a player that lost focus does not stop the new one by releasing',
    () async {
      final first = Object();
      final second = Object();
      var secondPaused = 0;
      AudioFocus.claim(first, () {});
      AudioFocus.claim(second, () => secondPaused++);

      AudioFocus.release(first);
      await Future<void>.delayed(Duration.zero);

      expect(AudioFocus.owner.value, same(second));
      expect(secondPaused, 0);

      AudioFocus.claim(Object(), () => secondPaused++);
      expect(secondPaused, 1);
    },
  );

  test('releasing the owner clears it, and the handle is dropped', () async {
    final player = Object();
    var paused = 0;
    AudioFocus.claim(player, () => paused++);
    AudioFocus.release(player);
    await Future<void>.delayed(Duration.zero);

    expect(AudioFocus.owner.value, isNull);

    // A stale pause callback must not fire for the next owner.
    AudioFocus.claim(Object(), () => paused++);
    expect(paused, 0);
  });
}
