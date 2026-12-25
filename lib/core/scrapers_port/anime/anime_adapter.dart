import '../../models/video_source.dart';
import '../common.dart' show FoundStream;
import '../port_adapter.dart' show videoSourcesFrom;
import 'anime_meta.dart' show Anime;
import 'anime_models.dart' show StreamSource;
import 'anime_registry.dart' show workingAnimeServers;

/// Every anime server that carries [anime], asked for [episode].
///
/// Each is asked in parallel and given [timeout]; a server that fails, stalls
/// or has nothing is dropped without holding up the rest. [only] limits the run
/// to those server names (the ports screen); null asks every one that fits.
Future<List<VideoSource>> runAnimeServers({
  required Anime anime,
  required int episode,
  Iterable<String>? only,
  Duration timeout = const Duration(seconds: 25),
}) async {
  final wanted = only?.toSet();
  final servers = [
    for (final s in workingAnimeServers)
      if (s.adult == anime.isAdult)
        if (wanted == null || wanted.contains(s.name)) s,
  ];

  final results = await Future.wait([
    for (final s in servers)
      s
          .fetch(anime, episode)
          .timeout(timeout)
          .then(
            (stream) => stream == null
                ? const <VideoSource>[]
                : videoSourcesFrom([_found(stream.source)], s.name),
          )
          .catchError((Object _) => const <VideoSource>[]),
  ]);

  final seen = <String>{};
  return [
    for (final list in results)
      for (final v in list)
        if (seen.add('${v.url}|${v.quality ?? ''}')) v,
  ];
}

/// An anime server's stream as the shared converter expects it.
FoundStream _found(StreamSource s) => FoundStream(
  url: s.url,
  server: s.server,
  quality: s.quality.isEmpty ? 'Auto' : s.quality,
  type: s.hls ? 'hls' : 'mp4',
  headers: s.headers,
  audio: s.audio,
  qualities: s.qualities,
  subtitles: s.subtitles,
  thumbsVtt: s.thumbsVtt,
);
