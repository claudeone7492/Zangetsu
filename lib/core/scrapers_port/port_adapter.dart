import '../models/video_source.dart';
import 'common.dart';
import 'port_film_source.dart';

/// Runs the vendored VyseTV sources for one title and hands back what they
/// found as the app's [VideoSource]s.
///
/// Each source is asked in parallel and given [timeout]; one that fails or
/// stalls is dropped without holding up the rest. [only] limits the run to
/// those ids (Settings order); when null every ready source is asked.
Future<List<VideoSource>> runPortedSources({
  required FilmQuery query,
  Iterable<String>? only,
  Duration timeout = const Duration(seconds: 20),
}) async {
  final wanted = only?.toSet();
  final sources = [
    for (final s in portedFilmSources)
      if (wanted == null || wanted.contains(s.id))
        if (s.isReady)
          if (!(s.filmsOnly && query.isTv))
            if (!(s.showsOnly && !query.isTv)) s,
  ];

  final results = await Future.wait([
    for (final s in sources)
      _one(s, query, timeout).catchError((Object e) {
        assert(() {
          // ignore: avoid_print
          print('ported source ${s.id} failed: $e');
          return true;
        }());
        return const <VideoSource>[];
      }),
  ]);

  final seen = <String>{};
  return [
    for (final list in results)
      for (final v in list)
        if (seen.add('${v.url}|${v.quality ?? ''}')) v,
  ];
}

Future<List<VideoSource>> _one(
  FilmSource source,
  FilmQuery query,
  Duration timeout,
) async {
  final scraper = source.scraper;
  if (scraper == null) return const [];
  final found = await scraper(query).timeout(timeout);
  return videoSourcesFrom(found, source.name);
}

/// One source's results as picker rows: one row per URL, with the size ladder
/// a server lists split into a row each, best first.
List<VideoSource> videoSourcesFrom(List<FoundStream> found, String sourceName) {
  final out = <VideoSource>[];
  for (final f in found) {
    final subtitles = [
      for (final t in f.subtitles)
        Subtitle(
          url: t.url,
          lang: t.lang,
          label: t.language == t.lang ? null : t.language,
          providerName: sourceName,
          format: t.format,
        ),
    ];
    final rungs = f.qualities.isEmpty
        ? [(label: f.quality, url: f.url)]
        : [for (final q in f.qualities) (label: q.label, url: q.url)];
    for (final rung in rungs) {
      final quality = _quality(rung.label, rung.url);
      out.add(
        VideoSource(
          url: rung.url,
          quality: quality,
          label: '${f.label ?? f.server} · $quality · $sourceName',
          container: _container(f.type, rung.url),
          headers: f.headers.isEmpty ? null : f.headers,
          kind: _kind(f.audio),
          audioLang: f.audio,
          subtitles: subtitles,
        ),
      );
    }
  }
  return out;
}

String _quality(String raw, String url) {
  final q = raw.trim();
  if (q.isEmpty || q.toLowerCase() == 'auto') {
    return RegExp(r'2160|4k', caseSensitive: false).hasMatch(url)
        ? '4K'
        : 'Auto';
  }
  return q;
}

SourceContainer _container(String? type, String url) {
  final t = (type ?? '').toLowerCase();
  final u = url.toLowerCase();
  if (t == 'torrent' || u.startsWith('magnet:')) {
    return SourceContainer.torrent;
  }
  if (t == 'hls' || t == 'm3u8' || u.contains('.m3u8')) {
    return SourceContainer.hls;
  }
  if (t == 'mp4' || t == 'mkv' || u.endsWith('.mp4') || u.endsWith('.mkv')) {
    return SourceContainer.mp4;
  }
  // DASH has no enum value yet; `unknown` makes the player sniff the URL.
  return SourceContainer.unknown;
}

/// Only what the source states. A link that says 'Hindi' for every title is
/// the site's own audio, not necessarily a dub, so nothing is inferred.
AudioKind _kind(String? audio) {
  final a = audio?.toLowerCase();
  if (a == null || a.isEmpty) return AudioKind.unknown;
  if (a.contains('dub')) return AudioKind.dub;
  if (a.contains('sub')) return AudioKind.sub;
  return AudioKind.unknown;
}
