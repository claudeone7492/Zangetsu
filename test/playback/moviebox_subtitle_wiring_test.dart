import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:watch_app/core/models/video_source.dart';
import 'package:watch_app/core/playback/subtitle_language.dart';

/// The MovieBox provider used to hardcode `subtitles: []`, so a Chinese drama
/// the API ships twelve caption languages for reached the player with none.
/// The fixture is the provider's real `getVideoSources` payload for
/// "Pull Strings" E01 after the caption endpoint was wired in.
void main() {
  List<Subtitle> subs() {
    final payload = jsonDecode(
      File('test/fixtures/moviebox_pull_strings_ep1.json').readAsStringSync(),
    ) as List;
    return VideoSource.fromJson(payload.first as Map<String, dynamic>).subtitles;
  }

  test('the provider payload keeps every advertised caption', () {
    final tracks = subs();
    expect(tracks, hasLength(12));
    expect(
      tracks.map((s) => s.lang),
      containsAll(<String>['en', 'ar', 'es', 'fr', 'hi', 'pt', 'ur']),
    );
    expect(tracks.every((s) => s.url.isNotEmpty), isTrue);
  });

  test('the player picks the preferred language out of the track list', () {
    final tracks = subs();
    expect(pickPreferredSub(tracks, languageByPref('en')!)?.lang, 'en');
    expect(pickPreferredSub(tracks, languageByPref('ar')!)?.lang, 'ar');
    expect(pickPreferredSub(tracks, languageByPref('hi')!)?.lang, 'hi');
    // Indonesian arrives as `in_id`; the provider normalises it to `id`.
    expect(pickPreferredSub(tracks, languageByPref('id')!)?.lang, 'id');
  });

  test('a language the source does not carry falls through, not to English', () {
    // This drama has no Chinese track, so a Chinese preference must not silently
    // resolve to the English one — the caller falls through to online search.
    expect(pickPreferredSub(subs(), languageByPref('zh')!), isNull);
  });
}
