import 'package:flutter_test/flutter_test.dart';
import 'package:watch_app/core/live/live_playlist_store.dart';
import 'package:watch_app/features/watch_together/party_live_share.dart';

void main() {
  test('a channel becomes room content the viewer can follow', () {
    final patch = liveChannelPatch(
      name: 'beIN SPORTS 2',
      url: 'http://stream.test/bein.m3u8',
      logo: 'http://img.test/bein.png',
      updatedAt: 1700000000000,
    );

    expect(patch['sourceId'], LivePlaylistStore.sourceId);
    expect(patch['showUrl'], 'http://stream.test/bein.m3u8');
    expect(patch['showTitle'], 'beIN SPORTS 2');
    expect(patch['cover'], 'http://img.test/bein.png');
    expect(patch['episodeUrl'], patch['showUrl']);
    expect(patch['episodeId'], patch['showUrl']);
    // 'playing' is what makes a viewer's follow-driver open the player rather
    // than sit on the choosing screen.
    expect(patch['mode'], 'playing');
    expect(patch['playing'], isTrue);
    expect(patch['positionMs'], 0);
    expect(patch['updatedAt'], 1700000000000);
  });

  test('a channel patch is a whole room state once filled in', () {
    final room = liveRoomState(
      name: 'BBC News',
      url: 'http://stream.test/bbc.m3u8',
      updatedAt: 1700000000000,
    );

    expect(room.sourceId, LivePlaylistStore.sourceId);
    expect(room.showTitle, 'BBC News');
    expect(room.episodeUrl, 'http://stream.test/bbc.m3u8');
    expect(room.mode, 'playing');
    expect(room.status, 'active');
    // The room is created empty-handed: the controller fills in the host.
    expect(room.code, isEmpty);
    expect(room.hostId, isEmpty);
  });

  test('a channel with no art still round-trips through the room map', () {
    final room = liveRoomState(name: 'Local', url: 'http://10.0.0.2/live');
    final again = liveRoomState(name: 'Local', url: 'http://10.0.0.2/live');
    expect(room.cover, isEmpty);
    expect(again.toMap()['episodeId'], room.toMap()['episodeId']);
  });
}
