// Nollywood provider — African catalogue over the MovieBox API.
//
// MovieBox (https://themoviebox.xyz) is a free, ad-supported catalogue whose
// web player talks to a public JSON API on h5-api.aoneroom.com. The API needs
// no account for home, search, detail or play; it mints an anonymous guest
// token on the first response and accepts it as a Bearer token afterwards.
//
// This provider keeps the catalogue African. Home rails come from MovieBox's
// own Nollywood shelf plus paged Nollywood/Yoruba/Naija/Nigerian/African
// searches; search biases the same way and falls back to a plain MovieBox
// search when the African-biased query has no hits. Every episode resolves
// through the same free play endpoint the MovieBox web player uses, so a
// listed episode is a playable episode — no subscription and no paywall.
//
// URLs carry what the next call needs: a show is `nl:<subjectId>|<slug>|<type>`
// and an episode is `nl:<subjectId>|<slug>|<type>|<se>|<ep>`.

var SOURCE_ID = 'nollywood';
var SITE = 'https://themoviebox.xyz';
var API = 'https://h5-api.aoneroom.com';
var PLAYER = 'https://mzfi.me';
var UA = 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36';

var MOVIE_TYPES = { 1: 1, 2: 1, 7: 1 };

// Genres the catalogue uses for African titles, plus the countries MovieBox
// reports for the same shelf. A subject is kept when either matches.
var AFRICAN_GENRES = [
  'nollywood', 'yoruba', 'igbo', 'hausa', 'naija', 'african'
];
var AFRICAN_COUNTRIES = {
  'nigeria': 1, 'ghana': 1, 'kenya': 1, 'south africa': 1,
  'cameroon': 1, 'tanzania': 1, 'uganda': 1, 'zambia': 1,
  'zimbabwe': 1, 'senegal': 1, 'ivory coast': 1, "côte d'ivoire": 1,
  'ethiopia': 1, 'rwanda': 1, 'botswana': 1, 'namibia': 1,
  'malawi': 1, 'mozambique': 1, 'angola': 1, 'benin': 1,
  'togo': 1, 'sierra leone': 1, 'liberia': 1, 'gambia': 1,
  'burkina faso': 1, 'mali': 1, 'niger': 1, 'chad': 1,
  'sudan': 1, 'somalia': 1, 'drc': 1, 'congo': 1
};

function getInfo() {
  return {
    name: 'Nollywood', lang: 'en', baseUrl: SITE,
    logo: SITE + '/favicon.ico', type: 'movie', version: '1.1.0'
  };
}

// ── HTTP ────────────────────────────────────────────────────────────────────
function _referer(slug) {
  if (slug) {
    return PLAYER + '/spa/videoPlayPage/movies/' + slug + '?type=%2Fmovie%2Fdetail';
  }
  return PLAYER + '/spa/videoPlayPage/movies/detail';
}

function _headers(slug, extra, deep) {
  var h = {
    'User-Agent': UA,
    'Accept': 'application/json, text/plain, */*',
    'Referer': _referer(slug),
    'Origin': PLAYER,
    'X-Client-Info': '{"timezone":"UTC"}',
    'X-Request-Lang': 'en',
    // The aoneroom edge rejects `detail`/`subject/play` without these headers,
    // and every value has to end in U+00A0 (non-breaking space) — see the gate
    // note in providers/moviebox.js. `subject/play` additionally needs the
    // `thief1` row; without it the edge answers 200 with a 23-second stub for
    // every episode instead of the stream.
    'X-Fetc-Url': 'h5sec\u00A0',
    'X-Fetch-Thief': 'everyday\u00A0',
    'X-No-High-Risk-Restrict': '0'
  };
  if (deep) h['X-Fetch-Thief1'] = 'everyday1\u00A0';
  if (extra) {
    for (var k in extra) {
      if (Object.prototype.hasOwnProperty.call(extra, k)) h[k] = extra[k];
    }
  }
  return h;
}

var _token = null;

function _captureToken(r) {
  var h = (r && r.headers) || {};
  var xuser = h['x-user'] || h['X-User'];
  if (xuser) {
    try {
      var j = JSON.parse(xuser);
      if (j && j.token) { _token = j.token; return _token; }
    } catch (e) { /* fall through to the cookie */ }
  }
  var sc = h['set-cookie'] || h['Set-Cookie'];
  if (sc) {
    var m = String(sc).match(/token=([^;,\s]+)/);
    if (m) { _token = m[1]; return _token; }
  }
  return null;
}

var HOME_PATH = '/wefeed-h5api-bff/home?host=' + encodeURIComponent(SITE.replace('https://', ''));

function _ensureToken() {
  if (_token) return Promise.resolve(_token);
  return fetch(API + HOME_PATH, { headers: _headers(null) })
    .then(function (r) { return _captureToken(r) || _token; })
    .catch(function () { return _token; });
}

function _request(method, path, slug, body, retried, deep) {
  return _ensureToken().then(function () {
    var h = _headers(slug, body != null ? { 'Content-Type': 'application/json' } : null, deep);
    if (_token) h['Authorization'] = 'Bearer ' + _token;
    return fetch(API + path, {
      method: method, headers: h,
      body: body != null ? JSON.stringify(body) : undefined
    });
  }).then(function (r) {
    _captureToken(r);
    if (!r.ok) throw new Error('Nollywood: HTTP ' + r.status);
    var j;
    try { j = JSON.parse(r.body || 'null'); }
    catch (e) { throw new Error('Nollywood: bad JSON'); }
    if (j && j.code && j.code !== 0) {
      var msg = String(j.message || ('code ' + j.code));
      if (!retried && /token/i.test(msg)) {
        _token = null;
        return _request(method, path, slug, body, true, deep);
      }
      throw new Error('Nollywood: ' + msg);
    }
    return (j && j.data) || {};
  });
}

function _get(path, slug) { return _request('GET', path, slug, null, false); }
function _post(path, slug, body) { return _request('POST', path, slug, body, false); }
function _home() { return _get(HOME_PATH, null); }

// ── mapping ─────────────────────────────────────────────────────────────────
function _showUrl(subjectId, slug, type) {
  return 'nl:' + subjectId + '|' + (slug || '') + '|' + (type == null ? '' : type);
}

function _episodeUrl(subjectId, slug, type, se, ep) {
  return _showUrl(subjectId, slug, type) + '|' + se + '|' + ep;
}

function _cover(cover) {
  if (!cover) return null;
  if (typeof cover === 'string') return cover;
  return cover.url || null;
}

function _trim(s) { return String(s).replace(/^\s+|\s+$/g, ''); }

function _genres(s) {
  var raw = (s && s.genre) || '';
  var parts = String(raw).split(',');
  var out = [];
  for (var i = 0; i < parts.length; i++) {
    var g = _trim(parts[i]);
    if (g.length) out.push(g);
  }
  return out;
}

function _score(s) {
  var v = parseFloat((s && s.imdbRatingValue) || '');
  if (!isFinite(v) || v <= 0) return null;
  return Math.round(v * 10);
}

function _isAfricanSubject(s) {
  if (!s) return false;
  var g = String(s.genre || '').toLowerCase();
  for (var i = 0; i < AFRICAN_GENRES.length; i++) {
    if (g.indexOf(AFRICAN_GENRES[i]) >= 0) return true;
  }
  var c = String(s.countryName || '').toLowerCase();
  return !!AFRICAN_COUNTRIES[c];
}

function _mapSubject(s) {
  if (!s || s.subjectId == null) return null;
  var type = s.subjectType;
  if (type != null && !MOVIE_TYPES[type]) return null;
  var slug = s.detailPath || '';
  var item = {
    id: String(s.subjectId),
    title: s.title || String(s.subjectId),
    cover: _cover(s.cover),
    banner: null,
    url: _showUrl(s.subjectId, slug, type),
    type: 'movie',
    sourceId: SOURCE_ID
  };
  var genres = _genres(s);
  if (genres.length) item.genres = genres;
  var score = _score(s);
  if (score != null) item.score = score;
  if (s.countryName) item.country = s.countryName;
  var synopsis = htmlText(s.description || s.introduction || '');
  if (synopsis) item.description = synopsis;
  return item;
}

function _mapSubjects(list) {
  var out = [];
  if (!list || !list.length) return out;
  for (var i = 0; i < list.length; i++) {
    var m = _mapSubject(list[i]);
    if (m) out.push(m);
  }
  return out;
}

function _mapAfrican(list) {
  var out = [];
  if (!list || !list.length) return out;
  for (var i = 0; i < list.length; i++) {
    if (!_isAfricanSubject(list[i])) continue;
    var m = _mapSubject(list[i]);
    if (m) out.push(m);
  }
  return out;
}

// ── catalogue ───────────────────────────────────────────────────────────────
var AFRICAN_QUERIES = ['Nollywood', 'Yoruba', 'Naija', 'Nigerian', 'African'];

function _searchItems(keyword, page) {
  return _post('/wefeed-h5api-bff/subject/search', null, {
    keyword: keyword, page: page || 1, perPage: 20
  }).then(function (d) { return d.items || []; });
}

function _hasAfricanTerm(q) {
  var s = String(q || '').toLowerCase();
  for (var i = 0; i < AFRICAN_QUERIES.length; i++) {
    if (s.indexOf(AFRICAN_QUERIES[i].toLowerCase()) >= 0) return true;
  }
  return false;
}

var _homeCache = null;
var _shortsCache = null;

function _homeRails(d) {
  var ops = (d && d.operatingList) || [];
  var out = [];
  for (var i = 0; i < ops.length; i++) {
    var o = ops[i];
    if (!o || !o.title || !o.subjects || !o.subjects.length) continue;
    var title = String(o.title).toLowerCase();
    if (title !== 'nollywood movie' && title !== 'nollywood') continue;
    var items = _mapAfrican(o.subjects);
    if (items.length) out.push({ title: 'Nollywood Movies', items: items });
  }
  return out;
}

function getHome(opts) {
  if (_homeCache) return Promise.resolve(_homeCache);
  var tasks = [_home().catch(function () { return {}; })];
  for (var i = 0; i < AFRICAN_QUERIES.length; i++) {
    tasks.push(
      _searchItems(AFRICAN_QUERIES[i], 1).catch(function () { return []; })
    );
  }
  return Promise.all(tasks).then(function (res) {
    var out = _homeRails(res[0]);
    var seen = {};
    for (var r = 0; r < out.length; r++) {
      for (var k = 0; k < out[r].items.length; k++) seen[out[r].items[k].id] = 1;
    }
    for (var q = 0; q < AFRICAN_QUERIES.length; q++) {
      var items = _mapAfrican(res[q + 1]);
      var fresh = [];
      for (var j = 0; j < items.length; j++) {
        if (!seen[items[j].id]) { seen[items[j].id] = 1; fresh.push(items[j]); }
      }
      if (fresh.length) out.push({ title: AFRICAN_QUERIES[q], items: fresh });
    }
    _homeCache = out;
    return out;
  }).catch(function () { return []; });
}

function _relevant(items, q) {
  var needle = q.toLowerCase();
  var out = [];
  for (var i = 0; i < items.length; i++) {
    if (String(items[i].title || '').toLowerCase().indexOf(needle) >= 0) out.push(items[i]);
  }
  return out;
}

function search(query, page, opts) {
  var q = _trim(query || '');
  if (!q) return Promise.resolve([]);
  var p = page || 1;
  var africanQuery = _hasAfricanTerm(q);
  var biased = africanQuery ? q : (q + ' Nollywood');
  return _searchItems(biased, p).then(function (items) {
    var african = _mapAfrican(items);
    // A broad word such as "love" makes the biased query return a generic
    // Nollywood page; keep only titles that actually contain the word. A query
    // that already names the shelf ("Yoruba") is allowed to return the shelf.
    if (africanQuery) return african.length ? african : [];
    var relevant = _relevant(african, q);
    if (relevant.length) return relevant;
    return _searchItems(q, p).then(function (all) {
      var again = _mapAfrican(all);
      var hits = _relevant(again, q);
      if (hits.length) return hits;
      return again.length ? again : _mapSubjects(all);
    });
  }).catch(function () { return []; });
}

// A flat feed for the reels-style shelf. One page per African query is enough
// to fill the row without turning app start into a twenty-request burst.
function getShorts(opts) {
  if (_shortsCache) return Promise.resolve(_shortsCache);
  var tasks = [];
  for (var i = 0; i < AFRICAN_QUERIES.length; i++) {
    tasks.push(_searchItems(AFRICAN_QUERIES[i], 1).catch(function () { return []; }));
  }
  return Promise.all(tasks).then(function (lists) {
    var out = [], seen = {};
    for (var i = 0; i < lists.length; i++) {
      var items = _mapAfrican(lists[i]);
      for (var j = 0; j < items.length; j++) {
        if (seen[items[j].id]) continue;
        seen[items[j].id] = 1;
        out.push(items[j]);
      }
    }
    _shortsCache = out;
    return out;
  }).catch(function () { return []; });
}

// ── detail / episodes ───────────────────────────────────────────────────────
function _parseShow(url) {
  var s = String(url || '');
  var i = s.indexOf(':');
  if (i >= 0) s = s.slice(i + 1);
  var parts = s.split('|');
  var type = parts[2] === '' ? null : parts[2];
  return {
    subjectId: parts[0], slug: parts[1],
    type: type == null ? null : parseInt(type, 10),
    se: parts[3], ep: parts[4]
  };
}

function _episodes(p, res, title) {
  var seasons = (res && res.seasons) || [];
  var eps = [];
  for (var i = 0; i < seasons.length; i++) {
    var s = seasons[i] || {};
    var se = (s.se == null) ? 0 : s.se;
    var maxEp = s.maxEp || 0;
    var allEp = String(s.allEp || '');
    var list = allEp ? allEp.split(',') : [];
    var nums = [];
    for (var k = 0; k < list.length; k++) {
      var n = parseInt(list[k], 10);
      if (n > 0) nums.push(n);
    }
    if (!nums.length) {
      if (maxEp <= 1 && se === 0) {
        nums = [0];
      } else {
        for (var e = 1; e <= maxEp; e++) nums.push(e);
      }
    }
    for (var j = 0; j < nums.length; j++) {
      var ep = nums[j];
      var label = (maxEp <= 1 && se === 0)
        ? (title || 'Movie')
        : (se > 1 ? ('S' + se + ' E' + ep) : ('Episode ' + ep));
      eps.push({
        id: String(se) + '-' + String(ep),
        title: label,
        number: eps.length + 1,
        url: _episodeUrl(p.subjectId, p.slug, p.type, se, ep)
      });
    }
  }
  if (!eps.length) {
    eps.push({
      id: '0-0', title: title || 'Movie', number: 1,
      url: _episodeUrl(p.subjectId, p.slug, p.type, 0, 0)
    });
  }
  return eps;
}

function _detail(showUrl) {
  var p = _parseShow(showUrl);
  if (!p.subjectId || !p.slug) return Promise.resolve(null);
  return _get('/wefeed-h5api-bff/detail?detailPath=' + encodeURIComponent(p.slug), p.slug)
    .then(function (d) {
      var s = d.subject || {};
      var res = d.resource || {};
      var type = (s.subjectType != null) ? s.subjectType : p.type;
      var slug = s.detailPath || p.slug;
      var title = s.title || p.subjectId;
      var genres = _genres(s);
      var studios = [];
      var staff = s.staffList || [];
      for (var i = 0; i < staff.length; i++) {
        if (staff[i] && staff[i].name) studios.push(staff[i].name);
      }
      var banner = null;
      var stills = s.stills || [];
      if (stills.length && stills[0]) banner = _cover(stills[0]);

      var detail = {
        id: String(s.subjectId || p.subjectId),
        title: title,
        url: _showUrl(s.subjectId || p.subjectId, slug, type),
        cover: _cover(s.cover), banner: banner,
        description: htmlText(s.description || ''),
        status: 'unknown', genres: genres, studios: studios,
        type: 'movie', sourceId: SOURCE_ID,
        episodes: _episodes({ subjectId: String(s.subjectId || p.subjectId), slug: slug, type: type }, res, title)
      };
      if (s.releaseDate) detail.year = String(s.releaseDate).slice(0, 4);
      var alt = s.alternativeTitle || s.originalTitle;
      if (alt && alt !== title) detail.englishTitle = alt;
      var score = _score(s);
      if (score != null) detail.score = score;
      if (s.countryName) detail.country = s.countryName;
      if (s.duration) detail.durationMins = Math.max(1, Math.round(s.duration / 60));
      return detail;
    });
}

function getDetail(url, opts) { return _detail(url); }

function getEpisodes(url, opts) {
  return _detail(url).then(function (d) { return (d && d.episodes) || []; });
}

// ── streams ─────────────────────────────────────────────────────────────────
function _container(url) {
  var u = String(url || '').toLowerCase();
  if (u.indexOf('.m3u8') >= 0 || u.indexOf('m3u8') >= 0) return 'hls';
  if (u.indexOf('.mpd') >= 0) return 'dash';
  if (u.indexOf('.mp4') >= 0) return 'mp4';
  return 'unknown';
}

// A teaser is the stub the edge serves when it does not consider the caller
// unlocked: 23 seconds / ~800 KB, for every title. Nothing on MovieBox's
// catalogue is under a minute, so duration alone is the test.
function _looksTeaser(s) {
  var dur = Number(s && s.duration);
  var size = Number(String((s && s.size) || '').replace(/[^0-9]/g, ''));
  if (dur) return dur <= 45;
  return size > 0 && size < 2000000;
}

function _delay(ms) {
  return new Promise(function (resolve) {
    if (typeof setTimeout === 'function') setTimeout(resolve, ms);
    else resolve();
  });
}

function _allTeasers(streams) {
  for (var i = 0; i < streams.length; i++) {
    if (!_looksTeaser(streams[i])) return false;
  }
  return streams.length > 0;
}

function _play(p, attempt) {
  var path = '/wefeed-h5api-bff/subject/play?subjectId=' + encodeURIComponent(p.subjectId) +
    '&se=' + encodeURIComponent(p.se) + '&ep=' + encodeURIComponent(p.ep) +
    '&seep=all&detailPath=' + encodeURIComponent(p.slug) + '&streamSignType=1';
  return _request('GET', path, p.slug, null, false, true).then(function (d) {
    var streams = (d.streams || []).concat(d.hls || []).concat(d.dash || [])
      .concat(d.mp4 || []);
    if (!streams.length && attempt < 4) {
      return _delay(900 * (attempt + 1)).then(function () { return _play(p, attempt + 1); });
    }
    // Same stub rule as MovieBox: a sub-minute entry is the edge's preview,
    // never the episode, so retry once with a fresh token before believing it.
    if (streams.length && _allTeasers(streams) && attempt < 2) {
      _token = null;
      return _delay(700 * (attempt + 1)).then(function () { return _play(p, attempt + 1); });
    }
    return streams;
  });
}

function _b64Str(b64) {
  var bytes = globalThis.base64ToBytes(
    String(b64).replace(/-/g, '+').replace(/_/g, '/')
  );
  var out = '';
  var i = 0;
  while (i < bytes.length) {
    var c = bytes[i++];
    if (c < 0x80) {
      out += String.fromCharCode(c);
    } else if (c < 0xE0) {
      out += String.fromCharCode(((c & 0x1F) << 6) | (bytes[i++] & 0x3F));
    } else if (c < 0xF0) {
      out += String.fromCharCode(
        ((c & 0x0F) << 12) | ((bytes[i++] & 0x3F) << 6) | (bytes[i++] & 0x3F)
      );
    } else {
      var cp = ((c & 0x07) << 18) | ((bytes[i++] & 0x3F) << 12) |
        ((bytes[i++] & 0x3F) << 6) | (bytes[i++] & 0x3F);
      cp -= 0x10000;
      out += String.fromCharCode(
        0xD800 + ((cp >> 10) & 0x3FF), 0xDC00 + (cp & 0x3FF)
      );
    }
  }
  return out;
}

function _policyUrl(cookie) {
  if (!cookie || typeof cookie !== 'string') return null;
  var edge = /Edge-Cache-Cookie=urlprefix=([^:;\s]+)/.exec(cookie);
  if (edge) {
    try {
      var base = _b64Str(edge[1]).replace(/\/+$/, '');
      if (base) return base + '/index.mpd';
    } catch (_) {}
  }
  var cf = /CloudFront-Policy=([^;]+)/.exec(cookie);
  if (cf) {
    try {
      var raw = cf[1].replace(/-/g, '+').replace(/~/g, '/').replace(/_/g, '=');
      var root = JSON.parse(_b64Str(raw));
      var statement = root && root.Statement && root.Statement[0];
      var resource = statement && statement.Resource;
      if (resource && typeof resource === 'string') {
        var trimmed = resource.replace(/[\*\/]+$/, '');
        return /\.mpd$/i.test(trimmed) ? trimmed : trimmed + '/index.mpd';
      }
    } catch (_) {}
  }
  return null;
}

function _qualityLabel(res) {
  var first = String(res || '').split(',')[0].trim();
  var m = /(\d{3,4})/.exec(first);
  if (m) return m[1] + 'p';
  return first || null;
}

function _height(q) {
  var m = /(\d{3,4})/.exec(String(q || ''));
  return m ? parseInt(m[1], 10) : 0;
}

function _formatOf(s, url) {
  var f = String(s.format || '').toUpperCase();
  if (f === 'HLS') return 'hls';
  if (f === 'MP4') return 'mp4';
  if (f === 'MKV') return 'unknown';
  if (f === 'DASH') return 'unknown';
  return _container(url);
}

function getVideoSources(episodeUrl) {
  var p = _parseShow(episodeUrl);
  if (!p.subjectId || !p.slug || p.se == null || p.ep == null) return Promise.resolve([]);
  return _play(p, 0).then(function (streams) {
    var out = [];
    var seen = {};
    var playHeaders = { 'User-Agent': UA, 'Referer': PLAYER + '/', 'Origin': PLAYER };
    for (var i = 0; i < streams.length; i++) {
      var s = streams[i];
      var raw = s && (s.url || s.playUrl || s.resourceLink || s.streamUrl);
      if (!raw) continue;
      if (String(raw).indexOf('b164fbfb4347792950bdfbfb563d39d9') >= 0) continue;
      var signCookie = s.signCookie || s.sign_cookie || '';
      var url = _policyUrl(signCookie) || raw;
      if (seen[url]) continue;
      seen[url] = 1;
      var headers = {};
      for (var k in playHeaders) {
        if (Object.prototype.hasOwnProperty.call(playHeaders, k)) headers[k] = playHeaders[k];
      }
      if (signCookie) {
        headers[s.signHeaderKey || s.sign_header_key || 'Cookie'] = signCookie;
      }
      var quality = _qualityLabel(s.resolutions || s.resolution || s.quality || '');
      var format = String(s.format || '').toUpperCase();
      out.push({
        url: url,
        quality: quality,
        label: [quality, format, s.codecName].filter(Boolean).join(' \u00B7 '),
        container: _formatOf(s, url),
        headers: headers,
        kind: 'unknown',
        audioLang: s.language || s.lanName || null,
        subtitles: [],
        _teaser: _looksTeaser(s)
      });
    }
    // A preview stub is not an episode: never offer it, and if it is all the
    // edge returned, report nothing so the viewer retries instead of watching
    // a twenty-second advert.
    out = out.filter(function (s) { return !s._teaser; });
    if (!out.length) return [];
    for (var j = 0; j < out.length; j++) delete out[j]._teaser;
    out.sort(function (a, b) {
      var d = _height(b.quality) - _height(a.quality);
      if (d !== 0) return d;
      if (a.container === b.container) return 0;
      return a.container === 'mp4' ? -1 : 1;
    });
    return out;
  }).catch(function () { return []; });
}
