import 'package:flutter_test/flutter_test.dart';
import 'package:watch_app/core/live/channel_art.dart';

void main() {
  test('a channel spelled the plain way finds its art', () {
    expect(channelArtFor('beIN Sports'), isNotNull);
    expect(channelArtFor('cartoon network'), isNotNull);
  });

  test('playlists that add qualifiers still match', () {
    final art = channelArtFor('beIN SPORTS 2 AR HD');
    expect(art, isNotNull);
    expect(art!.logo, contains('BeIN_Sports'));
  });

  test('the longest name wins, so a channel is not dressed as its parent', () {
    final deportes = channelArtFor('ESPN Deportes');
    final plain = channelArtFor('ESPN');
    expect(deportes, isNotNull);
    expect(plain, isNotNull);
    expect(deportes!.logo, isNot(plain!.logo));
  });

  test('punctuation and double spacing do not defeat a match', () {
    expect(channelArtFor('  CNN  '), isNotNull);
    expect(channelArtFor('BBC-One UK'), channelArtFor('BBC One UK'));
  });

  test('nothing matches an unknown channel or an empty name', () {
    expect(channelArtFor('Some Local Community Channel'), isNull);
    expect(channelArtFor(''), isNull);
    expect(channelArtFor('   '), isNull);
  });

  test('a whole word is required: no matches inside a longer word', () {
    // "amc" must not be found inside "camchat".
    expect(channelArtFor('Camchat Local'), isNull);
  });

  test('a card gets the poster when there is one, else the logo', () {
    final withPoster = channelArtFor('CNN');
    expect(withPoster!.poster, isNotNull);
    expect(withPoster.best, withPoster.poster);

    final logoOnly = channelArtFor('Abu Dhabi Sports');
    expect(logoOnly!.logo, isNotNull);
    expect(logoOnly.poster, isNull);
    expect(logoOnly.best, logoOnly.logo);
  });

  test('catalogue urls carry no tracking parameters', () {
    for (final entry in kChannelArt.entries) {
      expect(entry.value.logo ?? entry.value.poster, isNotNull);
      expect(entry.value.logo ?? '', isNot(contains('utm_source')));
      expect(entry.value.poster ?? '', isNot(contains('utm_source')));
    }
  });
}
