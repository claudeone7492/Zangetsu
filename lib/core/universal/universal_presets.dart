import 'universal_config.dart';

/// A family of manga sites that share one theme, described well enough that a
/// site running it can be added from its address alone.
///
/// Ported from VyseTV 1.1.8's `data/manga/sites/` — Madara, MangaThemesia and
/// the one-series blogs — where each family is a hand-written scraper. Here it
/// is a universal config instead, so the same family costs no code: the preset
/// writes the config, the engine already in the app reads it.
class UniversalPreset {
  const UniversalPreset({
    required this.id,
    required this.name,
    required this.note,
    required this.build,
  });

  /// Stable key, kept in the saved record so the family a site was added as
  /// survives a restart.
  final String id;
  final String name;

  /// One line about it for the picker: what the family is, and what it costs.
  final String note;

  /// The config for one site of this family. [baseUrl] is the site's address;
  /// [lang] is what its chapters are in.
  final Map<String, dynamic> Function({
    required String name,
    required String baseUrl,
    String lang,
  })
  build;

  UniversalConfig configFor({
    required String name,
    required String baseUrl,
    String lang = 'en',
  }) =>
      UniversalConfig.fromJson(build(name: name, baseUrl: baseUrl, lang: lang));
}

/// The family a stored config was added as, when it was added from a preset.
/// Kept in the config's own JSON, so it survives a restart and a backup.
String? presetIdOf(Map<String, dynamic> raw) {
  final id = '${raw['preset'] ?? ''}'.trim();
  return id.isEmpty ? null : id;
}

/// The site's id from its address: `https://mangasite.com/` → `mangasite`.
String siteIdOf(String baseUrl) {
  final host = Uri.tryParse(baseUrl)?.host ?? baseUrl;
  final parts = host.split('.').where((p) => p.isNotEmpty).toList();
  final bare = parts.length > 2 && parts.first == 'www'
      ? parts.sublist(1)
      : parts;
  final name = bare.isEmpty ? host : bare.first;
  return name.toLowerCase().replaceAll(RegExp(r'[^a-z0-9-]+'), '');
}

/// WordPress manga theme, the one most scanlation sites run: cards in the
/// search page's tab list, chapters in `li.wp-manga-chapter`, pictures in
/// `.reading-content` with the real address in `data-src`.
Map<String, dynamic> _madara({
  required String name,
  required String baseUrl,
  String lang = 'en',
}) => {
  'id': 'us-${siteIdOf(baseUrl)}',
  'name': name,
  'baseUrl': baseUrl,
  'preset': 'madara',
  'type': 'manga',
  'lang': lang,
  'homeUrl': '/',
  'catalogs': [
    {
      'id': 'latest',
      'name': 'Latest',
      'path': '/page/{page}/?s=&post_type=wp-manga&m_orderby=latest',
      'item': '.c-tabs-item__content, .page-item-detail, .manga-item',
      'title': '.post-title a, h3 a',
      'href': '.post-title a@href, h3 a@href',
      'poster': 'img@src',
    },
    {
      'id': 'popular',
      'name': 'Popular',
      'path': '/page/{page}/?s=&post_type=wp-manga&m_orderby=views',
      'item': '.c-tabs-item__content, .page-item-detail, .manga-item',
      'title': '.post-title a, h3 a',
      'href': '.post-title a@href, h3 a@href',
      'poster': 'img@src',
    },
  ],
  'search': {
    'path': '/page/{page}/?s={query}&post_type=wp-manga',
    'item': '.c-tabs-item__content, .page-item-detail, .manga-item',
    'title': '.post-title a, h3 a',
    'href': '.post-title a@href, h3 a@href',
    'poster': 'img@src',
  },
  'detail': {
    'title': '.post-title h1, h1',
    'poster': '.summary_image img@src',
    'overview': '.description-summary, .summary__content, .manga-excerpt',
    'genres': '.genres-content a',
    'status': '.post-status .summary-content',
  },
  'episodes': {
    'item': 'li.wp-manga-chapter',
    'title': 'a',
    'href': 'a@href',
    'date': '.chapter-release-date',
  },
  'pages': {
    'item': '.reading-content img, .page-break img, img.wp-manga-chapter-img',
    'attribute': 'data-src',
  },
};

/// MangaThemesia, the other WordPress manga theme: cards in `.bsx`, chapters
/// in `#chapterlist`, pictures in `#readerarea`.
Map<String, dynamic> _themesia({
  required String name,
  required String baseUrl,
  String lang = 'en',
}) => {
  'id': 'us-${siteIdOf(baseUrl)}',
  'name': name,
  'baseUrl': baseUrl,
  'preset': 'themesia',
  'type': 'manga',
  'lang': lang,
  'homeUrl': '/',
  'catalogs': [
    {
      'id': 'latest',
      'name': 'Latest',
      'path': '/manga/?page={page}&order=update',
      'item': '.bsx, .listupd .bs',
      'title': '.tt, h3, .ntitle',
      'href': 'a@href',
      'poster': 'img@src',
    },
    {
      'id': 'popular',
      'name': 'Popular',
      'path': '/manga/?page={page}&order=popular',
      'item': '.bsx, .listupd .bs',
      'title': '.tt, h3, .ntitle',
      'href': 'a@href',
      'poster': 'img@src',
    },
  ],
  'search': {
    'path': '/page/{page}/?s={query}',
    'item': '.bsx, .listupd .bs',
    'title': '.tt, h3, .ntitle',
    'href': 'a@href',
    'poster': 'img@src',
  },
  'detail': {
    'title': 'h1.entry-title, .seriestuheader h1, h1',
    'poster': '.thumb img, .thumbook img',
    'overview': '.entry-content[itemprop=description], .synp .entry-content',
    'genres': '.mgen a, .seriestugenre a, .genxed a',
    'status': '.imptdt',
  },
  'episodes': {
    'item': '#chapterlist li, .eplister li',
    'title': '.chapternum, .epl-num, a',
    'href': 'a@href',
    'date': '.chapterdate, .epl-date',
  },
  'pages': {'item': '#readerarea img, .reader-area img', 'attribute': 'src'},
};

/// A blog for one series (or a handful): the home page is the series, every
/// link that numbers a chapter is a chapter, and the page with the most
/// pictures is the chapter.
Map<String, dynamic> _oneSeries({
  required String name,
  required String baseUrl,
  String lang = 'en',
}) => {
  'id': 'us-${siteIdOf(baseUrl)}',
  'name': name,
  'baseUrl': baseUrl,
  'preset': 'one-series',
  'type': 'manga',
  'lang': lang,
  'homeUrl': '/',
  'catalogs': [
    {
      'id': 'series',
      'name': 'Series',
      'path': '/',
      'item': 'html',
      'title': 'h1',
      'href': '/',
      'poster': 'meta[property=og:image]@content',
    },
  ],
  'search': {'path': '/', 'item': 'html', 'title': 'h1', 'href': '/'},
  'detail': {
    'title': 'h1',
    'poster': 'meta[property=og:image]@content',
    'overview': 'meta[property=og:description]@content',
  },
  'episodes': {
    'item': 'a[href*=chapter], a[href*=/ch-]',
    'title': '@text',
    'href': '@href',
  },
  'pages': {
    'item':
        '.reading-content img, #readerarea img, .entry-content img, '
        'article img, main img',
    'attribute': 'src',
  },
};

/// The families a site can be added as, in the order the picker shows them.
const List<UniversalPreset> universalPresets = [
  UniversalPreset(
    id: 'madara',
    name: 'Madara',
    note: 'The WordPress manga theme most scanlation sites run',
    build: _madara,
  ),
  UniversalPreset(
    id: 'themesia',
    name: 'MangaThemesia',
    note: 'The other WordPress manga theme: chapter lists in #chapterlist',
    build: _themesia,
  ),
  UniversalPreset(
    id: 'one-series',
    name: 'One-series blog',
    note: 'A blog for one series: its home page is the series',
    build: _oneSeries,
  ),
];

/// The preset saved under [id], or null when the record names a family this
/// build no longer knows.
UniversalPreset? presetById(String? id) {
  for (final p in universalPresets) {
    if (p.id == id) return p;
  }
  return null;
}
