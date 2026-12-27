import 'package:flutter/material.dart';

import '../../core/media_server/media_server_api.dart';
import '../../core/media_server/media_server_models.dart';
import '../../core/media_server/media_server_store.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../l10n/l10n.dart';
import 'media_server_play.dart';

/// The channels a Jellyfin or Emby server's tuner is feeding it.
///
/// Upstream VyseTV browsed server Live TV through its own IPTV chrome; this
/// page is the smaller version that matches the rest of the app: the channel
/// list, the programme on now under each name, and a tap that opens the app's
/// player on the server's stream — so resume points, played flags and the
/// server's dashboard all behave as they do for films.
class MediaServerLiveScreen extends StatefulWidget {
  const MediaServerLiveScreen({super.key, required this.server, this.client});

  final MediaServer server;

  /// Injected by tests.
  final MediaServerApi? client;

  static Route<void> route(MediaServer server, {MediaServerApi? client}) =>
      MaterialPageRoute(
        builder: (_) => MediaServerLiveScreen(server: server, client: client),
      );

  @override
  State<MediaServerLiveScreen> createState() => _MediaServerLiveScreenState();
}

class _MediaServerLiveScreenState extends State<MediaServerLiveScreen> {
  late final MediaServerApi _client =
      widget.client ?? MediaServerStore.clientFor(widget.server);
  late Future<List<MediaItem>> _channels;

  @override
  void initState() {
    super.initState();
    _channels = _client.liveChannels(widget.server);
  }

  Future<void> _play(MediaItem channel) async {
    try {
      await playMediaServerItem(
        context: context,
        server: widget.server,
        item: channel,
        showTitle: channel.name,
      );
    } on MediaServerException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message), backgroundColor: AppColors.danger),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.defaultBg,
      appBar: AppBar(
        backgroundColor: AppColors.defaultBg,
        title: Text(context.l10n.mediaServerLiveTv, style: AppText.title),
      ),
      body: FutureBuilder<List<MediaItem>>(
        future: _channels,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  snapshot.error is MediaServerException
                      ? (snapshot.error as MediaServerException).message
                      : context.l10n.mediaServerLiveTvNone,
                  style: AppText.caption,
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }
          final channels = snapshot.data ?? const <MediaItem>[];
          if (channels.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  context.l10n.mediaServerLiveTvNone,
                  style: AppText.caption,
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }
          return ListView.builder(
            itemCount: channels.length,
            itemBuilder: (context, i) {
              final channel = channels[i];
              return ListTile(
                onTap: () => _play(channel),
                leading: SizedBox(
                  width: 64,
                  height: 40,
                  child: channel.imageTag == null
                      ? const Icon(Icons.live_tv_rounded)
                      : Image.network(
                          _client
                              .imageUrl(channel.id, width: 128)
                              .toString(),
                          headers: _client.imageHeaders(widget.server),
                          fit: BoxFit.contain,
                          errorBuilder: (_, _, _) =>
                              const Icon(Icons.live_tv_rounded),
                        ),
                ),
                title: Text(
                  channel.name,
                  style: AppText.body,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: channel.overview == null
                    ? null
                    : Text(
                        channel.overview!,
                        style: AppText.caption,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                trailing: const Icon(Icons.play_arrow_rounded),
              );
            },
          );
        },
      ),
    );
  }
}
