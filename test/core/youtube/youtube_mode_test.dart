import 'package:flutter_test/flutter_test.dart';
import 'package:watch_app/core/mode/content_mode.dart';
import 'package:watch_app/core/models/provider_info.dart';
import 'package:watch_app/core/ui/source_switcher.dart';
import 'package:watch_app/core/youtube/youtube_provider.dart';

/// The source is only useful if the app agrees what it is: a video shelf in
/// Streaming mode, absent from Manga/Novel, and kept out of Shorts (which is a
/// short-drama surface, narrowed by id).
void main() {
  test('YouTube belongs to Streaming and nothing else', () {
    expect(
      sourceIdMatchesContentMode(YoutubeProvider.id, ContentMode.anime),
      isTrue,
    );
    expect(
      sourceIdMatchesContentMode(YoutubeProvider.id, ContentMode.manga),
      isFalse,
    );
    expect(
      sourceIdMatchesContentMode(YoutubeProvider.id, ContentMode.novel),
      isFalse,
    );
    expect(
      sourceIdMatchesContentMode(YoutubeProvider.id, ContentMode.shorts),
      isFalse,
    );
  });

  test('its rows are typed movie, not anime', () {
    expect(sourceTypeOf(YoutubeProvider.id), ProviderType.movie);
  });
}
