import 'package:flutter/material.dart';

import '../../core/di/injector.dart';
import '../../core/live/live_playlist_store.dart';
import '../../core/theme/app_colors.dart';
import 'model/room_state.dart';
import 'ui/party_player_route.dart';
import 'watch_together_controller.dart';

/// What a live channel looks like as room content.
///
/// A channel is its own stream, so `showUrl` carries the URL and there is one
/// "episode" whose id is that URL. Marking the mode `playing` is what makes a
/// viewer's follow-driver open the player instead of the choosing screen.
Map<String, dynamic> liveChannelPatch({
  required String name,
  required String url,
  String? logo,
  bool playing = true,
  int? updatedAt,
}) => {
  'sourceId': LivePlaylistStore.sourceId,
  'sourceLabel': 'Live TV',
  'showTitle': name,
  'showUrl': url,
  'cover': logo ?? '',
  'episodeId': url,
  'episodeNumber': null,
  'episodeUrl': url,
  'positionMs': 0,
  'playing': playing,
  'rate': 1.0,
  'mode': 'playing',
  'updatedAt': updatedAt ?? DateTime.now().millisecondsSinceEpoch,
};

/// A whole room around one channel, for a party started from Live TV.
RoomState liveRoomState({
  required String name,
  required String url,
  String? logo,
  int? updatedAt,
}) {
  final patch = liveChannelPatch(
    name: name,
    url: url,
    logo: logo,
    updatedAt: updatedAt,
  );
  return RoomState(
    code: '',
    hostId: '',
    hostName: '',
    hostAvatar: '',
    sourceId: patch['sourceId'] as String,
    sourceLabel: patch['sourceLabel'] as String,
    showUrl: url,
    showTitle: name,
    cover: logo ?? '',
    episodeId: url,
    episodeNumber: null,
    episodeUrl: url,
    category: 'sub',
    malId: null,
    tmdbId: null,
    positionMs: 0,
    playing: true,
    rate: 1.0,
    updatedAt: patch['updatedAt'] as int,
    status: 'active',
    mode: 'playing',
  );
}

/// Hands [name] to Party: starts a party around it when there is none, or
/// pushes it into the one being hosted.
///
/// Answers whether anything happened, so the caller can say so when the viewer
/// is not signed in — a watch party needs an account, live TV does not.
Future<bool> shareLiveChannelToParty(
  BuildContext context, {
  required String name,
  required String url,
  String? logo,
}) async {
  if (!sl.isRegistered<WatchTogetherController>()) return false;
  final controller = sl<WatchTogetherController>();
  if (!WatchTogetherController.isEnabled) return false;

  final messenger = ScaffoldMessenger.of(context);
  final navigator = Navigator.of(context);

  final running = controller.room;
  if (running == null) {
    try {
      await controller.host(liveRoomState(name: name, url: url, logo: logo));
    } catch (_) {
      if (controller.room == null) {
        messenger.showSnackBar(
          const SnackBar(
            content: Text("Couldn't start the party"),
            backgroundColor: AppColors.danger,
          ),
        );
        return false;
      }
    }
  } else if (controller.isHost) {
    controller.replaceContent(
      liveChannelPatch(name: name, url: url, logo: logo),
    );
  } else {
    messenger.showSnackBar(
      const SnackBar(
        content: Text('Only the host can change what the party watches'),
      ),
    );
    return false;
  }

  final room = controller.room;
  if (room != null && navigator.mounted) {
    await navigator.push(buildPartyPlayerRoute(room));
  }
  return true;
}
