// A preset is only worth shipping if a site running that theme actually reads
// through it, so each family is exercised end to end against pages shaped like
// the real theme's: cards, a series page, its chapter list, and a chapter whose
// pictures the theme keeps out of `src`.

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:watch_app/core/universal/universal_presets.dart';
import 'package:watch_app/core/universal/universal_provider.dart';
import 'package:watch_app/core/universal/universal_selector.dart';

class _Server {
  _Server(this._srv);

  final HttpServer _srv;
  final Map<String, String Function(Uri)> _routes = {};

  static Future<_Server> start() async {
    final srv = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final s = _Server(srv);
    srv.listen((req) async {
      final handler = s._routes[req.uri.path];
      if (handler == null) {
        req.response.statusCode = HttpStatus.notFound;
        await req.response.close();
        return;
      }
      req.response.headers.contentType = ContentType.html;
      req.response.write(handler(req.uri));
      await req.response.close();
    });
    return s;
  }

  String get base => 'http://127.0.0.1:${_srv.port}';

  void on(String path, String Function(Uri) body) => _routes[path] = body;

  Future<void> close() => _srv.close(force: true);
}

Future<String> _http(String url, {Map<String, String>? headers}) async {
  final client = HttpClient();
  final req = await client.getUrl(Uri.parse(url));
  headers?.forEach(req.headers.set);
  final res = await req.close();
  final body = await res.transform(utf8.decoder).join();
  client.close();
  return body;
}

const _madaraCards = '''
<html><body>
  <div class="c-tabs-item__content">
    <div class="post-title"><h3><a href="/manga/one/">One Piece</a></h3></div>
    <img src="/covers/one.jpg">
  </div>
  <div class="c-tabs-item__content">
    <h3><a href="/manga/two/">Two Piece</a></h3>
  </div>
</body></html>''';

const _madaraSeries = '''
<html><body>
  <div class="post-title"><h1>One Piece</h1></div>
  <div class="summary_image"><img src="/covers/one.jpg"></div>
  <div class="description-summary">Pirates.</div>
  <div class="genres-content"><a href="/genre/action">Action</a></div>
  <div class="post-status"><div class="summary-content">Ongoing</div></div>
  <ul>
    <li class="wp-manga-chapter"><a href="/manga/one/chapter-2/">Chapter 2</a>
      <span class="chapter-release-date">May 1</span></li>
    <li class="wp-manga-chapter"><a href="/manga/one/chapter-1/">Chapter 1</a>
      <span class="chapter-release-date">Apr 1</span></li>
  </ul>
</body></html>''';

const _madaraChapter = '''
<html><body>
  <div class="reading-content">
    <img src="data:image/gif;base64,R0lGOD" data-src="/pages/1.jpg">
    <img data-src="/pages/2.jpg">
  </div>
</body></html>''';

const _themesiaCards = '''
<html><body><div class="listupd">
  <div class="bsx"><a href="/manga/solo/"></a><div class="tt">Solo Leveling</div>
    <img src="/covers/solo.jpg"></div>
</div></body></html>''';

const _themesiaSeries = '''
<html><body>
  <h1 class="entry-title">Solo Leveling</h1>
  <div class="thumb"><img src="/covers/solo.jpg"></div>
  <div class="entry-content" itemprop="description">Hunters.</div>
  <div class="mgen"><a href="/genre/action">Action</a></div>
  <div id="chapterlist">
    <li data-num="1"><a href="/solo/ch-1/"><span class="chapternum">Ch. 1</span></a></li>
  </div>
</body></html>''';

const _themesiaChapter = '''
<html><body><div id="readerarea">
  <img src="/solo/1/01.jpg"><img src="/solo/1/02.jpg">
</div></body></html>''';

const _oneSeriesHome = '''
<html><head>
  <meta property="og:image" content="/covers/opm.jpg">
  <meta property="og:description" content="A hero for fun.">
</head><body>
  <h1>One Punch Man</h1>
  <a href="/chapter-2/">Chapter 2</a>
  <a href="/chapter-1/">Chapter 1</a>
  <a href="/about/">About</a>
</body></html>''';

const _oneSeriesChapter = '''
<html><body><div class="entry-content">
  <img src="/opm/1/01.jpg"><img src="/opm/1/02.jpg">
</div></body></html>''';

void main() {
  group('Madara', () {
    late _Server srv;
    late UniversalProvider p;
    late List<Uri> asked;

    setUp(() async {
      asked = [];
      srv = await _Server.start();
      srv.on('/page/1/', (uri) {
        asked.add(uri);
        return _madaraCards;
      });
      srv.on('/manga/one/', (_) => _madaraSeries);
      srv.on('/manga/one/chapter-1/', (_) => _madaraChapter);
      p = UniversalProvider(
        config: universalPresets
            .firstWhere((x) => x.id == 'madara')
            .configFor(name: 'Test Manga', baseUrl: srv.base),
        fetch: (url, {headers}) {
          asked.add(Uri.parse(url));
          return _http(url, headers: headers);
        },
      );
    });

    tearDown(() => srv.close());

    test('search asks the theme and reads its cards', () async {
      final hits = await p.search('one', 1);
      expect(hits.map((h) => h.title), ['One Piece', 'Two Piece']);
      expect(hits.first.url, '${srv.base}/manga/one/');
      expect(hits.first.cover, '${srv.base}/covers/one.jpg');
      expect(asked.first.queryParameters['s'], 'one');
      expect(asked.first.queryParameters['post_type'], 'wp-manga');
    });

    test('the series page gives its facts and its chapters', () async {
      final d = await p.getDetail('${srv.base}/manga/one/');
      expect(d.title, 'One Piece');
      expect(d.description, 'Pirates.');
      expect(d.genres, ['Action']);
      expect(d.cover, '${srv.base}/covers/one.jpg');

      final eps = await p.getEpisodes('${srv.base}/manga/one/');
      expect(eps.map((e) => e.url), [
        '${srv.base}/manga/one/chapter-2/',
        '${srv.base}/manga/one/chapter-1/',
      ]);
      expect(eps.first.title, 'Chapter 2');
    });

    test(
      'a chapter reads the real picture, not the lazy placeholder',
      () async {
        final pages = await p.getPages('${srv.base}/manga/one/chapter-1/');
        expect(pages.map((p) => p.url), [
          '${srv.base}/pages/1.jpg',
          '${srv.base}/pages/2.jpg',
        ]);
      },
    );
  });

  group('MangaThemesia', () {
    late _Server srv;
    late UniversalProvider p;

    setUp(() async {
      srv = await _Server.start();
      srv.on('/page/1/', (_) => _themesiaCards);
      srv.on('/manga/solo/', (_) => _themesiaSeries);
      srv.on('/solo/ch-1/', (_) => _themesiaChapter);
      p = UniversalProvider(
        config: universalPresets
            .firstWhere((x) => x.id == 'themesia')
            .configFor(name: 'Test Stream', baseUrl: srv.base),
        fetch: (url, {headers}) => _http(url, headers: headers),
      );
    });

    tearDown(() => srv.close());

    test('cards, chapters and pages read through the theme', () async {
      final hits = await p.search('solo', 1);
      expect(hits.single.title, 'Solo Leveling');
      expect(hits.single.url, '${srv.base}/manga/solo/');

      final eps = await p.getEpisodes('${srv.base}/manga/solo/');
      expect(eps.single.url, '${srv.base}/solo/ch-1/');
      expect(eps.single.title, 'Ch. 1');

      final pages = await p.getPages('${srv.base}/solo/ch-1/');
      expect(pages.map((x) => x.url), [
        '${srv.base}/solo/1/01.jpg',
        '${srv.base}/solo/1/02.jpg',
      ]);
    });
  });

  group('One-series blog', () {
    late _Server srv;
    late UniversalProvider p;

    setUp(() async {
      srv = await _Server.start();
      srv.on('/', (_) => _oneSeriesHome);
      srv.on('/chapter-1/', (_) => _oneSeriesChapter);
      p = UniversalProvider(
        config: universalPresets
            .firstWhere((x) => x.id == 'one-series')
            .configFor(name: 'Test Blog', baseUrl: srv.base),
        fetch: (url, {headers}) => _http(url, headers: headers),
      );
    });

    tearDown(() => srv.close());

    test('the home page is the series', () async {
      final home = await p.getHome();
      final item = home!.single.items.single;
      expect(item.title, 'One Punch Man');
      expect(item.cover, '${srv.base}/covers/opm.jpg');
    });

    test('only links that number a chapter are chapters', () async {
      final eps = await p.getEpisodes('${srv.base}/');
      expect(eps.map((e) => e.url), [
        '${srv.base}/chapter-2/',
        '${srv.base}/chapter-1/',
      ]);
      expect(eps.first.title, 'Chapter 2');
    });

    test('the chapter page is its pictures', () async {
      final pages = await p.getPages('${srv.base}/chapter-1/');
      expect(pages.map((x) => x.url), [
        '${srv.base}/opm/1/01.jpg',
        '${srv.base}/opm/1/02.jpg',
      ]);
    });
  });

  group('presets', () {
    test('every preset builds a config the engine accepts', () {
      for (final preset in universalPresets) {
        final c = preset.configFor(
          name: 'A Site',
          baseUrl: 'https://a-site.example',
        );
        expect(c.id, 'us-a-site', reason: preset.id);
        expect(c.type, 'manga', reason: preset.id);
        expect(c.search, isNotNull, reason: preset.id);
        expect(c.episodes, isNotNull, reason: preset.id);
        expect(c.pages, isNotNull, reason: preset.id);
      }
    });

    test('the id comes from the address, so two sites never collide', () {
      expect(siteIdOf('https://www.manga-site.com/'), 'manga-site');
      expect(siteIdOf('https://reader.example.co.uk/x'), 'reader');
      expect(presetById('madara')!.name, 'Madara');
      expect(presetById('nope'), isNull);
    });

    test('a fallback list may carry an attribute on every part', () {
      final doc = UniversalSelector.parse(
        '<div class="card"><h4><a href="/second">Second</a></h4></div>',
      );
      final card = UniversalSelector.elements(doc, '.card').single;
      expect(
        UniversalSelector.readIn(card, '.post-title a@href, h4 a@href'),
        '/second',
      );
    });

    test('an item that is itself the link reads its own attribute', () {
      final doc = UniversalSelector.parse('<a href="/ch-1/">Chapter 1</a>');
      final a = UniversalSelector.elements(doc, 'a[href]').single;
      expect(UniversalSelector.readIn(a, '@href'), '/ch-1/');
      expect(UniversalSelector.readIn(a, '@text'), 'Chapter 1');
      expect(UniversalSelector.readIn(a, ''), isNull);
    });
  });
}
