// PineDrama provider — https://pinedrama.com
//
// PineDrama is TikTok's overseas short-drama catalogue: vertical episodes,
// 1–3 minutes each, English audio. The site renders the series page with the
// full episode_list and exposes one unauthenticated JSON route for playback:
//
//   GET /api/episode/getEpisodePlayUrl?series_slug=<slug>&language=en&episode_id=<n>
//   → { code: 200, data: { url: "https://v.pinedrama.com/.../v.f101303.mp4?sign=..." } }
//
// The signed MP4 is a full episode (not a preview). Its CDN rejects requests
// without a pinedrama.com Referer, so the source carries that header.
//
// URLs: a show is `pd:<slug>` and an episode is `pd:<slug>|<episodeId>`.

var SOURCE_ID = 'pinedrama';
var SITE = 'https://pinedrama.com';
var UA = 'Mozilla/5.0 (Linux; Android 10; K) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/147.0.0.0 Mobile Safari/537.36';

function getInfo() {
  return {
    name: 'PineDrama', lang: 'en', baseUrl: SITE,
    logo: SITE + '/favicon.ico', type: 'movie', version: '1.0.0'
  };
}

// ── HTML ────────────────────────────────────────────────────────────────────
function _decode(s) {
  return String(s || '')
    .replace(/&#x27;/gi, "'").replace(/&#39;/g, "'")
    .replace(/&quot;/g, '"').replace(/&amp;/g, '&')
    .replace(/&lt;/g, '<').replace(/&gt;/g, '>')
    .replace(/&#x([0-9a-f]+);/gi, function (_, h) {
      return String.fromCodePoint(parseInt(h, 16));
    })
    .replace(/&#(\d+);/g, function (_, d) {
      return String.fromCodePoint(parseInt(d, 10));
    });
}

function _html(url, referer) {
  var h = {
    'User-Agent': UA,
    'Accept': 'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8',
    'Accept-Language': 'en-US,en;q=0.9'
  };
  if (referer) h['Referer'] = referer;
  return fetch(url, { headers: h }).then(function (r) {
    if (!r.ok) throw new Error('PineDrama: HTTP ' + r.status);
    return r.body || '';
  });
}

function _meta(html, name) {
  var re = new RegExp(
    '<meta[^>]+(?:name|property)="' + name + '"[^>]+content="([^"]*)"', 'i');
  var m = re.exec(html);
  return m ? _decode(m[1]) : '';
}

function _title(html) {
  var m = /<title>([^<]*)<\/title>/i.exec(html);
  return m ? _decode(m[1]) : '';
}

function _cards(html) {
  var out = [], seen = {};
  var re = /<a[^>]+href="(?:https?:\/\/pinedrama\.com)?\/dramas\/([^"?#]+)(?:[?#][^"]*)?"[^>]*>([\s\S]*?)<\/a>/g;
  var m;
  while ((m = re.exec(html)) !== null) {
    var slug = m[1];
    if (!slug || seen[slug]) continue;
    seen[slug] = 1;
    var block = m[2];
    var label = /aria-label="([^"]*)"/.exec(m[0]) || /alt="([^"]*)"/.exec(block);
    var img = /<img[^>]+src="([^"]+)"/.exec(block);
    if (!img) {
      // Search results put the poster before the title link.
      var before = html.slice(Math.max(0, m.index - 1200), m.index);
      var imgs = before.match(/<img[^>]+src="([^"]+)"/g);
      if (imgs) img = /src="([^"]+)"/.exec(imgs[imgs.length - 1]);
    }
    out.push({
      id: slug,
      title: label ? _decode(label[1]) : slug.replace(/-/g, ' '),
      url: 'pd:' + slug,
      cover: img ? _decode(img[1]) : null,
      type: 'movie',
      sourceId: SOURCE_ID
    });
  }
  return out;
}

// ── home / browse ───────────────────────────────────────────────────────────
function getHome(opts) {
  // The root page is a marketing landing page for some clients; the genre
  // index always renders the poster grid.
  return Promise.all([
    _html(SITE + '/genres/all').catch(function () { return ''; }),
    _html(SITE + '/genres/romance').catch(function () { return ''; })
  ]).then(function (pages) {
    var all = _cards(pages[0]);
    var romans = _cards(pages[1]);
    var rails = [];
    if (all.length) rails.push({ title: 'All Short Dramas', items: all });
    if (romans.length) {
      var seen = {};
      for (var i = 0; i < all.length; i++) seen[all[i].id] = 1;
      var extra = [];
      for (var j = 0; j < romans.length; j++) {
        if (!seen[romans[j].id]) extra.push(romans[j]);
      }
      if (extra.length) rails.push({ title: 'Romance', items: extra });
    }
    return rails;
  }).catch(function () { return []; });
}

function popular(opts) {
  return getHome(opts).then(function (rails) {
    return (rails[0] && rails[0].items) || [];
  });
}

function getShorts(opts) {
  return getHome(opts).then(function (rails) {
    var out = [], seen = {};
    for (var i = 0; i < rails.length; i++) {
      var items = rails[i].items || [];
      for (var j = 0; j < items.length; j++) {
        var it = items[j];
        if (it && !seen[it.id]) { seen[it.id] = 1; out.push(it); }
      }
    }
    return out;
  }).catch(function () { return []; });
}

// ── search ──────────────────────────────────────────────────────────────────
// The site search only returns a handful of curated hits and ignores
// pagination. Its movie sitemap lists every drama slug (~11k), so a query the
// site does not really match falls back to a slug search over that catalogue.
var _catalogPromise = null;

function _loadCatalog() {
  if (_catalogPromise) return _catalogPromise;
  _catalogPromise = _html(SITE + '/sitemap/movie.xml').then(function (xml) {
    var out = [], seen = {};
    var re = /<loc>https:\/\/pinedrama\.com\/dramas\/([^<]+)<\/loc>/g;
    var m;
    while ((m = re.exec(xml)) !== null) {
      var slug = m[1];
      if (!slug || seen[slug]) continue;
      seen[slug] = 1;
      out.push({
        id: slug,
        title: slug.replace(/-/g, ' '),
        url: 'pd:' + slug,
        cover: null,
        type: 'movie',
        sourceId: SOURCE_ID
      });
    }
    return out;
  }).catch(function () {
    _catalogPromise = null;
    return [];
  });
  return _catalogPromise;
}

function _catalogSearch(q) {
  var ql = String(q || '').toLowerCase()
    .replace(/['\u2019]/g, '')
    .replace(/[^a-z0-9]+/g, '-')
    .replace(/^-+|-+$/g, '');
  if (!ql) return Promise.resolve([]);
  return _loadCatalog().then(function (catalog) {
    var hits = [];
    for (var i = 0; i < catalog.length && hits.length < 30; i++) {
      if (catalog[i].id.toLowerCase().indexOf(ql) >= 0) hits.push(catalog[i]);
    }
    return hits;
  });
}

function search(query, page, opts) {
  var q = String(query || '').trim();
  if (!q) return Promise.resolve([]);
  var p = page || 1;
  var url = SITE + '/search?keyword=' + encodeURIComponent(q);
  if (p > 1) url += '&page=' + p;
  return _html(url).then(function (html) {
    var rows = _cards(html);
    var ql = q.toLowerCase();
    var relevant = false;
    for (var i = 0; i < rows.length; i++) {
      if (String(rows[i].title || '').toLowerCase().indexOf(ql) >= 0) {
        relevant = true;
        break;
      }
    }
    if (relevant) return rows;
    return _catalogSearch(q).then(function (hits) {
      return hits.length ? hits : rows;
    });
  }).catch(function () {
    return _catalogSearch(q).catch(function () { return []; });
  });
}

// ── detail / episodes ───────────────────────────────────────────────────────
function _parseShow(url) {
  var s = String(url || '');
  var i = s.indexOf(':');
  if (i >= 0) s = s.slice(i + 1);
  return s.split('|')[0];
}

function _episodes(html, slug) {
  var out = [], seen = {};
  // The episode list lives in an escaped RSC payload.
  var clean = String(html || '').replace(/\\"/g, '"');
  var block = /"episode_list":\[([\s\S]*?)\]/.exec(clean);
  var src = block ? block[1] : clean;
  var re = /"can_play":(true|false),"episode_id":(\d+)/g;
  var m;
  while ((m = re.exec(src)) !== null) {
    if (m[1] !== 'true') continue;
    var n = parseInt(m[2], 10);
    if (!n || seen[n]) continue;
    seen[n] = 1;
    out.push({
      id: String(n),
      title: 'Episode ' + n,
      number: n,
      url: 'pd:' + slug + '|' + n
    });
  }
  if (!out.length) {
    var re2 = /"episode_id":(\d+)/g;
    while ((m = re2.exec(src)) !== null) {
      var e = parseInt(m[1], 10);
      if (!e || seen[e]) continue;
      seen[e] = 1;
      out.push({
        id: String(e),
        title: 'Episode ' + e,
        number: e,
        url: 'pd:' + slug + '|' + e
      });
    }
  }
  out.sort(function (a, b) { return a.number - b.number; });
  return out;
}

function getDetail(url, opts) {
  var slug = _parseShow(url);
  if (!slug) return Promise.resolve(null);
  return _html(SITE + '/dramas/' + slug).then(function (html) {
    var title = _meta(html, 'og:title') || _title(html);
    title = title.replace(/^Watch\s+/i, '')
      .replace(/\s+Full Episodes.*$/i, '')
      .replace(/\s*\|.*$/, '').trim();
    var cover = _meta(html, 'og:image') || null;
    var desc = _meta(html, 'description') || _meta(html, 'og:description') || '';
    var clean = html.replace(/\\"/g, '"');
    var genre = /"genre":"([^"]+)"/.exec(clean);
    return {
      id: slug,
      title: title || slug.replace(/-/g, ' '),
      url: 'pd:' + slug,
      cover: cover,
      banner: cover,
      description: htmlText(desc),
      status: 'unknown',
      genres: genre ? [_decode(genre[1])] : [],
      studios: [],
      type: 'movie',
      sourceId: SOURCE_ID,
      episodes: _episodes(html, slug)
    };
  }).catch(function () { return null; });
}

function getEpisodes(url, opts) {
  return getDetail(url, opts).then(function (d) { return (d && d.episodes) || []; });
}

// ── streams ─────────────────────────────────────────────────────────────────
function getVideoSources(episodeUrl) {
  var s = String(episodeUrl || '');
  var i = s.indexOf(':');
  if (i >= 0) s = s.slice(i + 1);
  var parts = s.split('|');
  var slug = parts[0], ep = parts[1];
  if (!slug || !ep) return Promise.resolve([]);
  var api = SITE + '/api/episode/getEpisodePlayUrl?series_slug=' +
    encodeURIComponent(slug) + '&language=en&episode_id=' + encodeURIComponent(ep);
  return fetch(api, {
    headers: {
      'User-Agent': UA,
      'Accept': 'application/json, text/plain, */*',
      'Referer': SITE + '/dramas/' + slug + '/ep' + ep
    }
  }).then(function (r) {
    if (!r.ok) throw new Error('PineDrama: HTTP ' + r.status);
    var j;
    try { j = JSON.parse(r.body || 'null'); }
    catch (e) { throw new Error('PineDrama: bad JSON'); }
    if (!j || Number(j.code) !== 200 || !j.data || !j.data.url) return [];
    return [{
      url: j.data.url,
      quality: 'HD',
      label: 'Episode ' + ep,
      container: 'mp4',
      headers: { 'User-Agent': UA, 'Referer': SITE + '/' },
      kind: 'unknown',
      subtitles: []
    }];
  }).catch(function () { return []; });
}
