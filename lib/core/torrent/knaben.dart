// The built-in torrent source: Knaben (knaben.org), a search engine over the
// public torrent sites. Ported from VyseTV 1.1.8 (`data/sources/knaben.dart`),
// itself ported from PlayTorrio (GPL-3.0): the search, and its rule for what
// counts as the right title, season and episode.
//
// Two things differ from the original. Knaben's own JSON API is asked first
// (exact sizes, no page layout to break on); the search page's own markup is
// kept as the fallback. And an episode is searched for twice, once as "s01e03"
// and once as "s01", so both single episodes and season packs come back.
//
// A result is only a torrent's name and info hash. Which file in it to play is
// decided when it opens (`PlayableTorrent`).

import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:html/parser.dart' as html;

import '../debrid/magnet_hash.dart';
import '../debrid/torrent_title.dart';

/// One torrent Knaben found.
class KnabenHit {
  const KnabenHit({
    required this.name,
    required this.infoHash,
    this.bytes,
    this.seeders = 0,
    this.trackers = const [],
    this.pack = false,
  });

  final String name;

  /// 40 lower-case hex characters.
  final String infoHash;
  final int? bytes;
  final int seeders;
  final List<String> trackers;

  /// A whole season (or more) in one torrent: the episode's file is found by
  /// name when it plays.
  final bool pack;

  KnabenHit asPack(bool pack) => KnabenHit(
    name: name,
    infoHash: infoHash,
    bytes: bytes,
    seeders: seeders,
    trackers: trackers,
    pack: pack,
  );

  /// The magnet this hit plays from, with its trackers.
  String magnet({String? name}) {
    final dn = Uri.encodeComponent(name ?? this.name);
    final tr = trackers.map((t) => '&tr=${Uri.encodeComponent(t)}').join();
    return 'magnet:?xt=urn:btih:$infoHash&dn=$dn$tr';
  }
}

/// The two HTTP calls, injected so the parsing and filtering are testable.
typedef KnabenPost =
    Future<({int status, String body})> Function(
      String url,
      Map<String, Object?> body,
    );
typedef KnabenGet =
    Future<({int status, String body})> Function(String url);

abstract final class Knaben {
  static const String _userAgent =
      'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 '
      '(KHTML, like Gecko) Chrome/147.0.0.0 Safari/537.36';
  static const String apiBase = 'https://api.knaben.org/v1';
  static const String searchBase = 'https://knaben.org/search';

  /// Knaben's category groups: TV, Movies, Anime.
  static const List<int> videoCategories = [2000000, 3000000, 6000000];

  /// Torrents for a film ([series] false; [year] narrows it) or one episode of
  /// a show, most seeded first. Throws when Knaben can't be reached at all.
  static Future<List<KnabenHit>> search({
    required String title,
    required bool series,
    int? year,
    int? season,
    int? episode,
    KnabenPost? post,
    KnabenGet? get,
  }) async {
    final clean = title.trim();
    if (clean.isEmpty) return const [];
    String two(int n) => n.toString().padLeft(2, '0');
    final queries = <String>[
      if (!series) (year != null ? '$clean $year' : clean),
      if (series && season != null) '$clean s${two(season)}',
      if (series && season != null && episode != null)
        '$clean s${two(season)}e${two(episode)}',
      if (series && season == null) clean,
    ];
    final doPost = post ?? _post;
    final doGet = get ?? _get;
    final lists = await Future.wait([
      for (final q in queries) _query(q, post: doPost, get: doGet),
    ]);
    final seen = <String>{};
    final all = [
      for (final l in lists)
        for (final h in l)
          if (seen.add(h.infoHash)) h,
    ];
    return filter(
      all,
      title: clean,
      series: series,
      year: year,
      season: season,
      episode: episode,
    );
  }

  /// One search: the API, or the search page when the API fails.
  static Future<List<KnabenHit>> _query(
    String query, {
    required KnabenPost post,
    required KnabenGet get,
  }) async {
    try {
      final r = await post(apiBase, {
        'query': query,
        'search_field': 'title',
        'order_by': 'seeders',
        'order_direction': 'desc',
        'size': 60,
        'categories': videoCategories,
        'hide_unsafe': true,
        'hide_xxx': true,
      });
      if (r.status == 200) return parseApi(r.body);
    } catch (_) {
      // the page below
    }
    final r = await get(
      '$searchBase/${Uri.encodeComponent(query)}/0/1/seeders',
    );
    if (r.status != 200) throw StateError('HTTP ${r.status}');
    return parseHtml(r.body);
  }

  /// The API's answer
  /// (`{"hits": [{title, hash, magnetUrl, bytes, seeders, categoryId}, …]}`).
  static List<KnabenHit> parseApi(String body) {
    final j = json.decode(body);
    final hits = j is Map ? (j['hits'] as List?) ?? const [] : const [];
    final out = <KnabenHit>[];
    for (final h in hits.whereType<Map>()) {
      final name = '${h['title'] ?? ''}'.trim();
      final magnet = '${h['magnetUrl'] ?? ''}';
      final hash =
          infoHashOf('${h['hash'] ?? ''}') ?? infoHashOf(magnet);
      if (name.isEmpty || hash == null) continue; // some entries are .torrent only
      final cats = [
        for (final c in (h['categoryId'] as List?) ?? const [])
          if (c is num) c.toInt(),
      ];
      if (cats.isNotEmpty &&
          !cats.any((c) => videoCategories.contains(c - c % 1000000))) {
        continue;
      }
      out.add(
        KnabenHit(
          name: name,
          infoHash: hash,
          bytes: (h['bytes'] as num?)?.toInt(),
          seeders: (h['seeders'] as num?)?.toInt() ?? 0,
          trackers: trackersOf(magnet),
        ),
      );
    }
    return out;
  }

  /// The search page, the way PlayTorrio reads it: one table row per torrent,
  /// with the name, the magnet link, the size (third cell) and the seeders
  /// (fifth).
  static List<KnabenHit> parseHtml(String body) {
    final out = <KnabenHit>[];
    for (final row in html.parse(body).querySelectorAll('table tbody tr')) {
      final cells = row.querySelectorAll('td');
      if (cells.length < 6) continue;
      final name = row.querySelector('.text-wrap.w-100 > a')?.text.trim() ?? '';
      final magnet =
          row.querySelector('a[href^="magnet:"]')?.attributes['href'] ?? '';
      final hash = infoHashOf(magnet);
      if (name.isEmpty || hash == null) continue;
      final category = cells[0].text.toLowerCase();
      if (!_videoWords.any(category.contains) &&
          RegExp(r'[a-z]').hasMatch(category)) {
        continue; // music, books, software…
      }
      out.add(
        KnabenHit(
          name: name,
          infoHash: hash,
          bytes: bytesOf(cells[2].text),
          seeders: int.tryParse(cells[4].text.trim().replaceAll(',', '')) ?? 0,
          trackers: trackersOf(magnet),
        ),
      );
    }
    return out;
  }

  static const List<String> _videoWords = ['movie', 'tv', 'anime', 'video'];

  static final _ptt = ParseTorrentTitle();
  static String _plain(String s) => s.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');

  /// PlayTorrio's rule: the torrent's name has to parse to exactly this title;
  /// for a show, a season in the name has to be this season, and an episode in
  /// the name this episode (none: a season pack, kept). A film's year in the
  /// name has to be the film's, give or take one, and an episode range
  /// (E01-E04) counts when the episode is inside it. Best seeded first.
  static List<KnabenHit> filter(
    List<KnabenHit> hits, {
    required String title,
    required bool series,
    int? year,
    int? season,
    int? episode,
  }) {
    final want = _plain(title);
    final out = <KnabenHit>[];
    for (final h in hits) {
      final Map<String, dynamic> p;
      try {
        p = _ptt.parse(h.name);
      } catch (_) {
        continue;
      }
      if (_plain('${p['title'] ?? ''}') != want) continue;
      final pYear = p['year'] as int?;
      if (!series) {
        if (year != null && pYear != null && (pYear - year).abs() > 1) continue;
        out.add(h);
        continue;
      }
      final pSeason = p['season'] as int?;
      final pEpisode = p['episode'] as int?;
      final range = p['episodeRange'] as List<int>?;
      if (season != null && pSeason != null && pSeason != season) continue;
      final inRange =
          episode != null &&
          range != null &&
          episode >= range[0] &&
          episode <= range[1];
      if (episode != null && pEpisode != null && pEpisode != episode && !inRange) {
        continue;
      }
      out.add(h.asPack(pEpisode == null || range != null));
    }
    out.sort((a, b) => b.seeders - a.seeders);
    return out;
  }

  /// The info hash in a magnet link (or a bare hash), as 40 lower-case hex
  /// characters; base32 magnets are converted. Null when there is none.
  static String? infoHashOf(String magnetOrHash) {
    final s = magnetOrHash.trim();
    final inMagnet = parseMagnetHash(s);
    if (inMagnet != null) return inMagnet;
    return parseMagnetHash('xt=urn:btih:$s');
  }

  /// The trackers a magnet link names (`&tr=…`).
  static List<String> trackersOf(String magnet) {
    final out = <String>[];
    for (final m in RegExp(r'[?&]tr=([^&]+)').allMatches(magnet)) {
      try {
        final t = Uri.decodeComponent(m.group(1)!);
        if (t.contains('://') && !out.contains(t)) out.add(t);
      } catch (_) {
        // a broken escape is simply not a tracker
      }
    }
    return out;
  }

  /// "885.68 MB" → bytes.
  static int? bytesOf(String text) {
    final m = RegExp(
      r'(\d+(?:[.,]\d+)?)\s*(TB|TiB|GB|GiB|MB|MiB|KB|KiB)\b',
      caseSensitive: false,
    ).firstMatch(text);
    if (m == null) return null;
    final n = double.tryParse(m.group(1)!.replaceAll(',', '.')) ?? 0;
    final u = m.group(2)!.toUpperCase();
    final mult = u.startsWith('T')
        ? 1e12
        : (u.startsWith('G') ? 1e9 : (u.startsWith('M') ? 1e6 : 1e3));
    return (n * mult).round();
  }

  // ── HTTP ────────────────────────────────────────────────────────────────

  static Future<({int status, String body})> _post(
    String url,
    Map<String, Object?> body,
  ) async {
    final r = await Dio().post<String>(
      url,
      data: json.encode(body),
      options: Options(
        responseType: ResponseType.plain,
        headers: {
          'User-Agent': _userAgent,
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
        receiveTimeout: const Duration(seconds: 20),
      ),
    );
    return (status: r.statusCode ?? 0, body: r.data ?? '');
  }

  static Future<({int status, String body})> _get(String url) async {
    final r = await Dio().get<String>(
      url,
      options: Options(
        responseType: ResponseType.plain,
        headers: {'User-Agent': _userAgent},
        receiveTimeout: const Duration(seconds: 20),
      ),
    );
    return (status: r.statusCode ?? 0, body: r.data ?? '');
  }
}
