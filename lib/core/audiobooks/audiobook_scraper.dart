import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'audiobook_model.dart';
import 'relevance_scorer.dart';

/// The audiobook sources wired into search. Every entry answered a live probe
/// on 2026-12-10 — see [audiobookSourceHosts] for what was checked and
/// [droppedAudiobookSources] for what did not.
enum AudiobookSource {
  golden(
    'goldenaudiobooks',
    'Golden Audiobooks',
    'https://goldenaudiobooks.com',
  ),
  fullLength(
    'fulllengthaudiobooks',
    'Full Length Audiobooks',
    'https://fulllengthaudiobooks.com',
  ),
  hot('hotaudiobooks', 'Hot Audiobooks', 'https://hotaudiobooks.com'),
  book('bookaudiobooks', 'Book Audiobooks', 'https://bookaudiobooks.com'),
  soul('audiobooks4soul', 'Audiobooks4Soul', 'https://audiobooks4soul.com'),
  audioAz('audioaz', 'AudioAZ', 'https://audioaz.com'),
  audionest('audionest', 'Audionest', 'https://search.audionestapp.com'),
  librivox('librivox', 'LibriVox', 'https://archive.org');

  const AudiobookSource(this.id, this.label, this.site);

  final String id;
  final String label;
  final String site;

  static AudiobookSource? byId(String id) {
    for (final s in values) {
      if (s.id == id) return s;
    }
    return null;
  }

  /// WordPress sites share one search-result and one chapter parser.
  bool get isWordPress => const {
    AudiobookSource.golden,
    AudiobookSource.fullLength,
    AudiobookSource.hot,
    AudiobookSource.book,
    AudiobookSource.soul,
  }.contains(this);
}

/// Sources that VyseTV shipped but that answer nothing today. Kept here so a
/// later pass knows they were checked rather than never seen.
const droppedAudiobookSources = {
  // /?s= answers 404 on every query; the domain no longer serves the
  // window.open(...) player the scraper looked for.
  'audiozaic': 'search returns 404, player markup gone',
  // librivox.org/api/feed/* answers 404 since the API was retired; this app
  // reaches LibriVox through archive.org instead (see [_searchLibriVox]).
  'librivox-api': 'feed API retired, replaced by archive.org metadata',
};

/// Searches the verified audiobook sources in parallel and ranks the merged
/// list against the query.
class AudiobookScraper {
  AudiobookScraper({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  static const _userAgent =
      'Mozilla/5.0 (Linux; Android 14) AppleWebKit/537.36 Chrome/131 Mobile '
      'Safari/537.36';
  static const _timeout = Duration(seconds: 12);

  static final instance = AudiobookScraper();

  Map<String, String> get _headers => const {
    'User-Agent': _userAgent,
    'Accept': 'text/html,application/json;q=0.9,*/*;q=0.8',
  };

  Future<List<Audiobook>> search(String query, {int perSource = 20}) async {
    final clean = query.trim();
    if (clean.isEmpty) return const [];

    final futures = <Future<List<Audiobook>>>[
      for (final source in AudiobookSource.values)
        _searchOne(source, clean, perSource)
            .timeout(const Duration(seconds: 8), onTimeout: () => const [])
            .catchError((Object e) {
              debugPrint('audiobook ${source.id} failed: $e');
              return const <Audiobook>[];
            }),
    ];
    return _rank((await Future.wait(futures)).expand((x) => x), clean);
  }

  /// [search] with the merge published as each source answers: the quick sites
  /// show up in under a second instead of waiting on the slowest.
  Stream<List<Audiobook>> searchProgressive(
    String query, {
    int perSource = 20,
  }) {
    final clean = query.trim();
    if (clean.isEmpty) return Stream.value(const []);
    final controller = StreamController<List<Audiobook>>();
    final arrived = <Audiobook>[];
    var pending = AudiobookSource.values.length;
    for (final source in AudiobookSource.values) {
      _searchOne(source, clean, perSource)
          .timeout(const Duration(seconds: 8), onTimeout: () => const [])
          .catchError((Object e) {
            debugPrint('audiobook ${source.id} failed: $e');
            return const <Audiobook>[];
          })
          .then((books) {
            arrived.addAll(books);
            if (!controller.isClosed) {
              controller.add(_rank(arrived, clean));
            }
            if (--pending == 0 && !controller.isClosed) controller.close();
          });
    }
    return controller.stream;
  }

  static List<Audiobook> _rank(Iterable<Audiobook> books, String query) {
    final merged = deduplicate(books);
    merged.sort(
      (a, b) => RelevanceScorer.score(
        title: b.title,
        query: query,
      ).compareTo(RelevanceScorer.score(title: a.title, query: query)),
    );
    return merged;
  }

  Future<List<Audiobook>> _searchOne(
    AudiobookSource source,
    String query,
    int limit,
  ) {
    if (source.isWordPress) {
      return _searchWordPress(source, query, limit);
    }
    return switch (source) {
      AudiobookSource.audioAz => _searchAudioAz(query, limit),
      AudiobookSource.audionest => _searchAudionest(query, limit),
      AudiobookSource.librivox => _searchLibriVox(query, limit),
      _ => Future.value(const []),
    };
  }

  /// Fetches playable chapters for [book]. Empty when the site changed shape;
  /// callers treat that as "this book cannot be played", never as a crash.
  Future<List<AudiobookChapter>> chapters(Audiobook book) async {
    final cached = _chapterCache[book.pageUrl];
    if (cached != null) return cached;
    final chapters = await _loadChapters(book);
    // Only successes are kept: a book that failed today may work tomorrow.
    if (chapters.isNotEmpty) {
      if (_chapterCache.length >= 8) {
        _chapterCache.remove(_chapterCache.keys.first);
      }
      _chapterCache[book.pageUrl] = chapters;
    }
    return chapters;
  }

  static final _chapterCache = <String, List<AudiobookChapter>>{};

  Future<List<AudiobookChapter>> _loadChapters(Audiobook book) async {
    try {
      final source = AudiobookSource.byId(book.source);
      if (source == null) return const [];
      // Awaited so a site-level throw lands in this catch instead of escaping
      // past it into the caller.
      if (source == AudiobookSource.soul) {
        return await _soulChapters(book.pageUrl);
      }
      if (source.isWordPress) {
        return await _wordPressChapters(book.pageUrl, source.id);
      }
      return await switch (source) {
        AudiobookSource.audioAz => _audioAzChapters(book.pageUrl),
        AudiobookSource.audionest => _audionestChapters(book.audioBookId),
        AudiobookSource.librivox => _archiveChapters(book.audioBookId),
        _ => Future.value(const []),
      };
    } catch (e, st) {
      debugPrint('audiobook chapters ${book.source} failed: $e\n$st');
      return const [];
    }
  }

  Future<http.Response> _get(String url, {Map<String, String>? headers}) =>
      _client
          .get(Uri.parse(url), headers: headers ?? _headers)
          .timeout(_timeout);

  // ---------------------------------------------------------------- WordPress

  Future<List<Audiobook>> _searchWordPress(
    AudiobookSource source,
    String query,
    int limit,
  ) async {
    final res = await _get(
      '${source.site}/?s=${Uri.encodeQueryComponent(query)}',
    );
    if (res.statusCode != 200) return const [];
    return parseWordPressResults(res.body, source: source.id, limit: limit);
  }

  /// These five sites share a theme but not a container: some wrap results in
  /// `<article>`, others only in `<h2 class="entry-title">`. Scanning headings
  /// and WordPress `rel="bookmark"` links covers all of them, where block
  /// matching found one result on three of them.
  @visibleForTesting
  static List<Audiobook> parseWordPressResults(
    String html, {
    required String source,
    int limit = 20,
  }) {
    final scoped = _withoutSidebars(html);
    final hits = <({int at, String url, String title})>[];
    for (final re in [
      _headingAnchor,
      _bookmarkAnchorHrefFirst,
      _bookmarkAnchorRelFirst,
    ]) {
      for (final m in re.allMatches(scoped)) {
        hits.add((at: m.start, url: m.group(1)!, title: _text(m.group(2)!)));
      }
    }
    hits.sort((a, b) => a.at.compareTo(b.at));

    final out = <Audiobook>[];
    final seen = <String>{};
    for (final hit in hits) {
      if (out.length >= limit) break;
      if (!_looksLikeBook(hit.url, hit.title)) continue;
      if (!seen.add(hit.url)) continue;
      final context = scoped.substring(
        hit.at > 1200 ? hit.at - 1200 : 0,
        hit.at + 700 > scoped.length ? scoped.length : hit.at + 700,
      );
      out.add(
        Audiobook(
          uuid: '${source}_${hit.url}',
          audioBookId: hit.url,
          dynamicSlugId: hit.url,
          title: cleanTitle(hit.title),
          coverImage: _coverFrom(context),
          source: source,
          pageUrl: hit.url,
        ),
      );
    }
    return out;
  }

  static final _headingAnchor = RegExp(
    r'<h[2-4][^>]*>\s*<a[^>]*href="([^"]+)"[^>]*>([\s\S]*?)</a>',
    caseSensitive: false,
  );
  static final _bookmarkAnchorHrefFirst = RegExp(
    r'<a[^>]*href="([^"]+)"[^>]*rel="bookmark"[^>]*>([\s\S]*?)</a>',
    caseSensitive: false,
  );
  static final _bookmarkAnchorRelFirst = RegExp(
    r'<a[^>]*rel="bookmark"[^>]*href="([^"]+)"[^>]*>([\s\S]*?)</a>',
    caseSensitive: false,
  );

  /// Sidebars repeat the site's newest books on every page; including them
  /// would fill a search for "dune" with whatever else shipped that week.
  static String _withoutSidebars(String html) => html
      .replaceAll(RegExp(r'<aside[\s\S]*?</aside>', caseSensitive: false), '')
      .replaceAll(
        RegExp(
          r'<div[^>]*class="[^"]*\bwidget[^"]*"[\s\S]*?</div>\s*</div>',
          caseSensitive: false,
        ),
        '',
      );

  static String _text(String raw) => raw
      .replaceAll(RegExp(r'<[^>]+>'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();

  static bool _looksLikeBook(String url, String title) {
    if (title.length < 3) return false;
    if (url.startsWith('#') || url.startsWith('javascript')) return false;
    for (final junk in const [
      '/category/',
      '/tag/',
      '/author/',
      '/page/',
      '/feed',
      '?s=',
      '/privacy',
      '/contact',
      '/about',
      '/dmca',
    ]) {
      if (url.contains(junk)) return false;
    }
    final lower = title.toLowerCase();
    for (final junk in const [
      'privacy policy',
      'terms of',
      'random posts',
      'recent posts',
      'popular posts',
      'menu',
      'search for',
      'home',
    ]) {
      if (lower == junk || lower.startsWith('$junk ')) return false;
    }
    return true;
  }

  static String _coverFrom(String block) {
    final img = RegExp(r'<img[^>]+>', caseSensitive: false).firstMatch(block);
    if (img == null) return '';
    for (final attr in const ['data-lazy-src', 'data-src', 'src']) {
      final m = RegExp(
        '$attr="([^"]+)"',
        caseSensitive: false,
      ).firstMatch(img.group(0)!);
      final value = m?.group(1);
      if (value == null) continue;
      if (value.startsWith('data:image') ||
          value.contains('histats.com') ||
          value.contains('yandex.ru')) {
        continue;
      }
      return value;
    }
    return '';
  }

  Future<List<AudiobookChapter>> _wordPressChapters(
    String pageUrl,
    String source,
  ) async {
    final res = await _get(pageUrl);
    if (res.statusCode != 200) return const [];
    final streams = extractStreams(res.body, baseUrl: pageUrl);
    return _titled(streams, referer: AudiobookSource.byId(source)!.site);
  }

  /// Audiobooks4Soul never puts a stream URL in the page: the player holds
  /// encrypted blobs that its own plugin decrypts one at a time. Chapter one
  /// decrypts to a "Soulful_Exploration" placeholder, which is dropped.
  Future<List<AudiobookChapter>> _soulChapters(String pageUrl) async {
    final res = await _get(pageUrl);
    if (res.statusCode != 200) return const [];
    final blobs = parseSoulBlobs(res.body);
    if (blobs.isEmpty) return const [];

    final decrypted = List<String?>.filled(blobs.length, null);
    for (var start = 0; start < blobs.length; start += 6) {
      final end = start + 6 > blobs.length ? blobs.length : start + 6;
      await Future.wait([
        for (var i = start; i < end; i++)
          _decryptSoulBlob(blobs[i]).then((url) => decrypted[i] = url),
      ]);
      // The endpoint answers 429 if asked faster than this.
      if (end < blobs.length) {
        await Future<void>.delayed(const Duration(milliseconds: 250));
      }
    }
    return _titled([
      for (final url in decrypted) ?url,
    ], referer: 'https://audiobooks4soul.com');
  }

  /// Their decrypt endpoint is rate limited (HTTP 429). One blob answering
  /// too fast must not cost the whole book, so a refusal earns a single slow
  /// retry instead of a dropped chapter.
  Future<String?> _decryptSoulBlob(String blob) async {
    for (var attempt = 0; attempt < 2; attempt++) {
      try {
        final res = await _get(
          'https://audiobooks4soul.com/wp-content/plugins/'
          'custom-story-audio/inc/security/decrypt.php'
          '?encrypted=${Uri.encodeComponent(blob)}',
          headers: {
            'User-Agent': _userAgent,
            'Referer': 'https://audiobooks4soul.com/',
          },
        );
        if (res.statusCode == 429 || res.statusCode == 403) {
          await Future<void>.delayed(const Duration(milliseconds: 900));
          continue;
        }
        final url = res.body.trim();
        if (res.statusCode != 200 || !url.startsWith('http')) return null;
        // Chapter one decrypts to the site's own demo file.
        if (url.contains('Soulful_Exploration')) return null;
        return url;
      } catch (_) {
        await Future<void>.delayed(const Duration(milliseconds: 300));
      }
    }
    return null;
  }

  @visibleForTesting
  static List<String> parseSoulBlobs(String html) {
    final block = RegExp(
      r'<div[^>]*class="[^"]*simp-playlist[^"]*"[\s\S]*?</div>',
      caseSensitive: false,
    ).firstMatch(html);
    if (block == null) return const [];
    return [
      for (final m in RegExp(
        r'''data-src=(?:'|")([^'"]+)(?:'|")''',
      ).allMatches(block.group(0)!))
        m.group(1)!,
    ];
  }

  static const _coveredExt = r'(?:mp3|m4b|m4a|ogg|aac)';

  /// Pulls audio URLs out of a page: `<source>`/`<audio>` tags, lazy-loaded
  /// `data-src` attributes and plain links to audio files.
  @visibleForTesting
  static List<String> extractStreams(String html, {String? baseUrl}) {
    final base = baseUrl == null ? null : Uri.tryParse(baseUrl);
    final seen = <String>{};
    final out = <String>[];
    void add(String? raw) {
      if (raw == null) return;
      final trimmed = raw.trim().replaceAll('&amp;', '&');
      if (trimmed.isEmpty || trimmed.startsWith('data:')) return;
      final resolved = base == null
          ? trimmed
          : base.resolve(trimmed).toString();
      if (seen.add(resolved)) out.add(resolved);
    }

    for (final re in [
      RegExp(r'''<source[^>]*\bsrc=["']([^"']+)["']''', caseSensitive: false),
      RegExp(r'''<audio[^>]*\bsrc=["']([^"']+)["']''', caseSensitive: false),
      RegExp(
        '\\bdata-src=["\']([^"\']+\\.$_coveredExt(?:\\?[^"\']*)?)["\']',
        caseSensitive: false,
      ),
      RegExp(
        '<a[^>]*\\bhref=["\']([^"\']+\\.$_coveredExt(?:\\?[^"\']*)?)["\']',
        caseSensitive: false,
      ),
    ]) {
      for (final m in re.allMatches(html)) {
        add(m.group(1));
      }
    }
    return out;
  }

  /// Title cleanup shared by the WordPress listings: strips the site's
  /// "… Audiobook Free" decoration and entity noise.
  @visibleForTesting
  static String cleanTitle(String raw) {
    const entities = {
      '&#8220;': '"',
      '&#8221;': '"',
      '&#8217;': "'",
      '&#8216;': "'",
      '&#8211;': '-',
      '&#8212;': '-',
      '&#038;': '&',
      '&#38;': '&',
      '&#39;': "'",
      '&apos;': "'",
      '&rsquo;': "'",
      '&lsquo;': "'",
      '&ldquo;': '"',
      '&rdquo;': '"',
      '&ndash;': '-',
      '&mdash;': '-',
      '&amp;': '&',
      '&quot;': '"',
      '&lt;': '<',
      '&gt;': '>',
    };
    var title = raw;
    entities.forEach((k, v) => title = title.replaceAll(k, v));
    title = title.replaceAll(
      RegExp(
        r'\[\s*(?:Listen|Download|Audiobook|Stream|MP3|Free)\s*\]',
        caseSensitive: false,
      ),
      '',
    );
    final quoted = RegExp(r'[""“]([^""”]+)[""”]').firstMatch(title);
    if (quoted != null && quoted.group(1)!.trim().isNotEmpty) {
      title = quoted.group(1)!;
    }
    final hadAudiobookWord = RegExp(
      r'audiobook',
      caseSensitive: false,
    ).hasMatch(title);
    title = title
        .replaceAll(RegExp('[""“”„‘’]'), '')
        .replaceAll(RegExp(r'\s*Audiobook\s*', caseSensitive: false), ' ')
        .replaceAll(RegExp(r'[,:\-–—\s]+$'), '')
        .replaceAll(RegExp(r'^[,:\-–—\s]+'), '')
        .trim();
    // "… of Dune Audiobook Free" leaves a dangling "Free" once the site's
    // word is stripped; only drop it when that word was actually there, so a
    // title like "Born Free" keeps its name.
    if (hadAudiobookWord) {
      title = title.replaceAll(RegExp(r'\s+Free!?$'), '').trim();
    }
    return title.isEmpty ? raw.trim() : title;
  }

  static List<AudiobookChapter> _titled(
    List<String> urls, {
    required String referer,
  }) {
    return [
      for (var i = 0; i < urls.length; i++)
        AudiobookChapter(
          title: urls.length == 1 ? 'Full Audiobook' : 'Chapter ${i + 1}',
          url: urls[i],
          httpHeaders: {'Referer': '$referer/', 'User-Agent': _userAgent},
        ),
    ];
  }

  // ------------------------------------------------------------------ AudioAZ

  /// AudioAZ's result cards put `title` before `href`, which the upstream
  /// regex did not allow — hence zero results there. Cards appear twice (cover
  /// and title), so results are de-duplicated by URL.
  @visibleForTesting
  static List<Audiobook> parseAudioAzSearch(String html, {int limit = 20}) {
    final anchorRe = RegExp(
      r'<a\b([^>]*)href="(/en/(?:audiobook|archive)/[^"]+)"([^>]*)>',
      caseSensitive: false,
    );
    final titleRe = RegExp(r'title="([^"]+)"', caseSensitive: false);
    final out = <Audiobook>[];
    final seen = <String>{};
    for (final m in anchorRe.allMatches(html)) {
      final path = m.group(2)!;
      if (!seen.add(path)) continue;
      final title = titleRe.firstMatch('${m.group(1)} ${m.group(3)}');
      final url = 'https://audioaz.com$path';
      out.add(
        Audiobook(
          uuid: 'az_$path',
          audioBookId: url,
          dynamicSlugId: url,
          title: (title?.group(1) ?? path.split('/').last).trim(),
          coverImage: '',
          source: AudiobookSource.audioAz.id,
          pageUrl: url,
        ),
      );
      if (out.length >= limit) break;
    }
    return out;
  }

  Future<List<Audiobook>> _searchAudioAz(String query, int limit) async {
    final res = await _get(
      'https://audioaz.com/en/search?q=${Uri.encodeQueryComponent(query)}',
    );
    if (res.statusCode != 200) return const [];
    return parseAudioAzSearch(res.body, limit: limit);
  }

  /// The detail page only shows chapter one in the player tag; the rest live
  /// in a `tracks` array its player script carries as escaped JSON, with each
  /// entry's own chapter title.
  Future<List<AudiobookChapter>> _audioAzChapters(String pageUrl) async {
    final res = await _get(pageUrl);
    if (res.statusCode != 200) return const [];
    return [
      for (final track in parseAudioAzTracks(res.body))
        AudiobookChapter(
          title: track.title,
          url: track.url,
          httpHeaders: {
            'Referer': 'https://audioaz.com/',
            'User-Agent': _userAgent,
          },
        ),
    ];
  }

  @visibleForTesting
  static List<({String title, String url})> parseAudioAzTracks(String html) {
    final flat = html.replaceAll(r'\"', '"').replaceAll(r'\/', '/');
    final out = <({String title, String url})>[];
    final seen = <String>{};
    for (final m in RegExp(
      r'"title":"([^"]*)","order":(\d+),"audio_url":"([^"]+)"',
    ).allMatches(flat)) {
      final url = m.group(3)!.trim();
      if (!url.startsWith('http') || !seen.add(url)) continue;
      final title = m.group(1)!.trim();
      out.add((
        title: title.isEmpty ? 'Chapter ${out.length + 1}' : title,
        url: url,
      ));
    }
    if (out.isNotEmpty) return out;

    // Older pages carried the file list without titles.
    for (final m in RegExp(
      r'https?://archive\.org/download/[^"\\\s]+?\.mp3',
      caseSensitive: false,
    ).allMatches(flat)) {
      final url = m.group(0)!;
      if (!seen.add(url)) continue;
      out.add((title: 'Chapter ${out.length + 1}', url: url));
    }
    return out;
  }

  // ---------------------------------------------------------------- Audionest

  Future<List<Audiobook>> _searchAudionest(String query, int limit) async {
    final res = await _client
        .post(
          Uri.parse(
            'https://search.audionestapp.com/indexes/trackfiles/search',
          ),
          headers: {
            ..._headers,
            'Authorization': 'Bearer MWJiNWM0MjA2N2ZkM2RiMDNhNWFmNGNk',
            'Content-Type': 'application/json',
          },
          body: json.encode({'q': query, 'limit': limit}),
        )
        .timeout(_timeout);
    if (res.statusCode != 200) return const [];
    final hits = (json.decode(res.body) as Map)['hits'];
    if (hits is! List) return const [];
    return [
      for (final hit in hits.whereType<Map>())
        if ('${hit['id'] ?? ''}'.isNotEmpty)
          Audiobook(
            uuid: 'nest_${hit['id']}',
            audioBookId: '${hit['id']}',
            dynamicSlugId: '${hit['id']}',
            title: '${hit['title'] ?? ''}'.trim(),
            author: '${hit['singer'] ?? ''}'.trim().isEmpty
                ? null
                : '${hit['singer']}'.trim(),
            coverImage: '${hit['thumbnailUrl'] ?? ''}',
            source: AudiobookSource.audionest.id,
            pageUrl: '${hit['id']}',
          ),
    ];
  }

  /// Audionest keeps chapter URLs in Firestore behind a Firestore rule that
  /// accepts any signed-in Firebase user, so it signs up an anonymous account
  /// with the app's public web key first.
  String? _audionestToken;
  DateTime? _audionestTokenExpiry;

  Future<String?> _audionestAuth({bool force = false}) async {
    final expiry = _audionestTokenExpiry;
    if (!force && _audionestToken != null && expiry != null) {
      if (DateTime.now().isBefore(expiry)) return _audionestToken;
    }
    final res = await _client
        .post(
          Uri.parse(
            'https://identitytoolkit.googleapis.com/v1/accounts:signUp?key='
            'AIzaSyAG-z_yl0_55NEYTEKGoVJyixtHG-FhnfA',
          ),
          headers: const {'Content-Type': 'application/json'},
          body: json.encode({'returnSecureToken': true}),
        )
        .timeout(_timeout);
    if (res.statusCode != 200) return null;
    final data = json.decode(res.body) as Map;
    final token = data['idToken'] as String?;
    if (token == null) return null;
    final seconds = int.tryParse('${data['expiresIn'] ?? '3600'}') ?? 3600;
    _audionestToken = token;
    _audionestTokenExpiry = DateTime.now().add(
      Duration(seconds: seconds > 120 ? seconds - 60 : seconds),
    );
    return token;
  }

  Future<List<AudiobookChapter>> _audionestChapters(String bookId) async {
    var token = await _audionestAuth();
    if (token == null) return const [];

    Future<http.Response> query(String tk) => _client
        .post(
          Uri.parse(
            'https://firestore.googleapis.com/v1/projects/learningfirebase-ae02f/'
            'databases/(default)/documents:runQuery',
          ),
          headers: {
            'Authorization': 'Bearer $tk',
            'Content-Type': 'application/json',
          },
          body: json.encode({
            'structuredQuery': {
              'from': [
                {'collectionId': 'TrackFiles'},
              ],
              'where': {
                'fieldFilter': {
                  'field': {'fieldPath': 'book_id'},
                  'op': 'EQUAL',
                  'value': {'integerValue': bookId},
                },
              },
              'limit': 1,
            },
          }),
        )
        .timeout(_timeout);

    var res = await query(token);
    if (res.statusCode == 401 || res.statusCode == 403) {
      token = await _audionestAuth(force: true);
      if (token == null) return const [];
      res = await query(token);
    }
    if (res.statusCode != 200) return const [];
    final rows = json.decode(res.body);
    if (rows is! List) return const [];
    for (final row in rows) {
      if (row is! Map) continue;
      final doc = row['document'];
      if (doc is! Map) continue;
      final values =
          (doc['fields']?['urlLink']?['arrayValue']?['values'] as List?) ?? [];
      final urls = [
        for (final v in values.whereType<Map>())
          if ('${v['stringValue'] ?? ''}'.startsWith('http'))
            '${v['stringValue']}',
      ];
      if (urls.isEmpty) continue;
      return _titled(urls, referer: 'https://audionestapp.com');
    }
    return const [];
  }

  // ----------------------------------------------------------------- LibriVox

  /// LibriVox retired its JSON feed API (`librivox.org/api/feed/*` now answers
  /// 404). The recordings themselves live in archive.org's `librivoxaudio`
  /// collection, whose public search and metadata APIs are both live.
  Future<List<Audiobook>> _searchLibriVox(String query, int limit) async {
    final uri = Uri.https('archive.org', '/advancedsearch.php', {
      'q': 'collection:librivoxaudio AND title:($query)',
      'fl[]': ['identifier', 'title', 'creator'],
      'rows': '$limit',
      'page': '1',
      'output': 'json',
    });
    final res = await _get('$uri');
    if (res.statusCode != 200) return const [];
    final docs = ((json.decode(res.body) as Map)['response'] as Map?)?['docs'];
    if (docs is! List) return const [];
    return [
      for (final doc in docs.whereType<Map>())
        if ('${doc['identifier'] ?? ''}'.isNotEmpty)
          Audiobook(
            uuid: 'librivox_${doc['identifier']}',
            audioBookId: '${doc['identifier']}',
            dynamicSlugId: '${doc['identifier']}',
            title: _archiveTitle(doc['title']),
            author: _archiveTitle(doc['creator']),
            coverImage: 'https://archive.org/services/img/${doc['identifier']}',
            source: AudiobookSource.librivox.id,
            pageUrl: 'https://archive.org/details/${doc['identifier']}',
          ),
    ];
  }

  static String _archiveTitle(Object? raw) {
    if (raw is List) return raw.isEmpty ? '' : _archiveTitle(raw.first);
    return '${raw ?? ''}'.trim();
  }

  Future<List<AudiobookChapter>> _archiveChapters(String identifier) async {
    final res = await _get('https://archive.org/metadata/$identifier');
    if (res.statusCode != 200) return const [];
    final files = (json.decode(res.body) as Map)['files'];
    if (files is! List) return const [];
    final chapters = <AudiobookChapter>[];
    for (final file in files.whereType<Map>()) {
      final name = '${file['name'] ?? ''}';
      if (!name.toLowerCase().endsWith('.mp3')) continue;
      final url =
          'https://archive.org/download/$identifier/${Uri.encodeComponent(name)}';
      final label = '${file['title'] ?? ''}'.trim();
      chapters.add(
        AudiobookChapter(
          title: label.isEmpty ? 'Chapter ${chapters.length + 1}' : label,
          url: url,
        ),
      );
    }
    chapters.sort((a, b) => a.url.compareTo(b.url));
    return chapters;
  }

  @visibleForTesting
  static List<Audiobook> deduplicate(Iterable<Audiobook> raw) {
    final byKey = <String, Audiobook>{};
    for (final b in raw) {
      final norm = b.title.toLowerCase().replaceAll(RegExp('[^a-z0-9]'), '');
      final key = norm.isEmpty ? b.uuid : norm;
      final existing = byKey[key];
      if (existing == null ||
          (existing.coverImage.isEmpty && b.coverImage.isNotEmpty)) {
        byKey[key] = b;
      }
    }
    return byKey.values.toList();
  }
}
