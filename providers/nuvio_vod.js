// Nuvio Streams provider — TMDB catalogue + Nuvio plugin scrapers.
//
// Nuvio (NuvioMedia/NuvioMobile) has no catalogue of its own for movies and TV:
// it carries a TMDB/Stremio list and resolves playback with *plugins*. A Nuvio
// plugin is a single CommonJS file that exports:
//
//   module.exports = {
//     getStreams(tmdbId, mediaType, season, episode, settings) -> Promise<[{
//       name, title, url, quality, type: 'hls'|'direct', headers, subtitles:
//       [{ url, language, name }], isDonation
//     }]>,
//     onSettings() -> [...field descriptors]   // optional
//   }
//
// `tmdbId` may be a TMDB id or an IMDb id (`tt…`); `mediaType` is `movie` or
// `tv`; season/episode are 1-based and only used for `tv`. This provider is the
// host for that contract, so a Nuvio plugin can be dropped in without porting
// its scraper by hand:
//
//   * catalogue (home / search / detail / episodes) comes from TMDB directly —
//     the same public v3 key the app already embeds;
//   * playback asks every plugin in [PLUGINS] for streams and merges the
//     answers into ordinary VideoSources;
//   * plugin code is fetched once from its repo, cached for the session, and
//     run inside our JS runtime through a small CommonJS shim.
//
// Handles: a show is `nv:<tmdbId>|<movie|tv>`, an episode adds `|<se>|<ep>`.
// Verified live: TMDB catalogue, plugin fetch, and the shim (see
// js_harness/nuvio_vod.test.mjs). A plugin whose upstream is Cloudflare-gated
// answers [] rather than throwing, so one dead scraper never sinks the list.

var SOURCE_ID = 'nuvio_vod';
var TMDB = 'https://api.themoviedb.org/3';
// Public v3 key, the same one the app embeds (lib/core/metadata/tmdb.dart).
var TMDB_KEY = 'fab792d6c5936a7332045ca4565c7353';
var IMG = 'https://image.tmdb.org/t/p/w500';
var UA = 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/137.0.0.0 Safari/537.36';

// Nuvio plugins, by repo. streamcraftlabs' pack is the reference multi-provider
// set (VidRock / VidNest / VidLink / VixSrc) and is what Nuvio ships by default;
// each entry names the types it can answer for.
var PLUGIN_BASE = 'https://raw.githubusercontent.com/streamcraftlabs/nuvio-plugin/main/providers/';
var PLUGINS = [
  { id: 'vidrock', name: 'VidRock', file: 'vidrock.js', types: ['movie', 'tv'] },
  { id: 'vidnest', name: 'VidNest', file: 'vidnest.js', types: ['movie', 'tv'] },
  { id: 'vidlink', name: 'VidLink', file: 'vidlink.js', types: ['movie', 'tv'] },
  { id: 'vixsrc', name: 'VixSrc', file: 'vixsrc.js', types: ['movie', 'tv'] }
];

function getInfo() {
  return {
    name: 'Nuvio Streams', lang: 'en', baseUrl: 'https://www.themoviedb.org',
    logo: 'https://www.themoviedb.org/favicon.ico', type: 'movie',
    version: '1.0.0'
  };
}

function _trim(s) { return String(s == null ? '' : s).trim(); }

function _q(params) {
  var out = [];
  for (var k in params) {
    if (params.hasOwnProperty(k) && params[k] != null) {
      out.push(encodeURIComponent(k) + '=' + encodeURIComponent(params[k]));
    }
  }
  return out.join('&');
}

function _tmdbJson(path, params) {
  var q = _q(params || {});
  var url = TMDB + path + '?' + (q ? q + '&' : '') + 'api_key=' + TMDB_KEY;
  return fetch(url, { headers: { 'User-Agent': UA, Accept: 'application/json' } })
    .then(function (r) {
      if (!r.ok) throw new Error('TMDB: HTTP ' + r.status);
      return JSON.parse(r.body || '{}');
    });
}

function _cover(p) { return p ? IMG + p : null; }

function _score(v) {
  var n = parseFloat(v);
  return isFinite(n) && n > 0 ? Math.round(n * 10) : null;
}

function _year(d) {
  var s = _trim(d);
  return s ? s.slice(0, 4) : null;
}

function _showUrl(tmdbId, type) { return 'nv:' + tmdbId + '|' + type; }

function _episodeUrl(tmdbId, type, se, ep) {
  return _showUrl(tmdbId, type) + '|' + se + '|' + ep;
}

function _mapSubject(m) {
  if (!m || m.id == null) return null;
  var type = m.media_type === 'tv' || m.first_air_date ? 'tv' : 'movie';
  if (m.media_type === 'person') return null;
  var item = {
    id: 'nv:' + m.id,
    title: m.title || m.name || ('TMDB ' + m.id),
    cover: _cover(m.poster_path),
    banner: _cover(m.backdrop_path),
    url: _showUrl(m.id, type),
    type: 'movie',
    sourceId: SOURCE_ID
  };
  var year = _year(m.release_date || m.first_air_date);
  if (year) item.year = year;
  var score = _score(m.vote_average);
  if (score != null) item.score = score;
  if (_trim(m.overview)) item.description = _trim(m.overview);
  return item;
}

function _mapSubjects(list) {
  var out = [];
  for (var i = 0; i < (list || []).length; i++) {
    var it = _mapSubject(list[i]);
    if (it) out.push(it);
  }
  return out;
}

function getHome() {
  return Promise.all([
    _tmdbJson('/movie/popular', { page: 1 }),
    _tmdbJson('/tv/popular', { page: 1 }),
    _tmdbJson('/trending/all/day', {})
  ]).then(function (res) {
    var sections = [];
    var trends = _mapSubjects(res[2].results).filter(function (i) { return i; });
    if (trends.length) sections.push({ title: 'Trending Today', items: trends });
    var movies = _mapSubjects(res[0].results);
    if (movies.length) sections.push({ title: 'Popular Movies', items: movies });
    var shows = _mapSubjects(res[1].results);
    if (shows.length) sections.push({ title: 'Popular Series', items: shows });
    return sections;
  }).catch(function () { return []; });
}

function popular() {
  return getHome().then(function (sections) {
    var out = [];
    for (var i = 0; i < sections.length; i++) out = out.concat(sections[i].items);
    return out;
  });
}

function search(query, page) {
  var q = _trim(query);
  if (!q) return Promise.resolve([]);
  return _tmdbJson('/search/multi', { query: q, page: page || 1, include_adult: false })
    .then(function (d) { return _mapSubjects(d.results); })
    .catch(function () { return []; });
}

function _parseShow(url) {
  var s = _trim(url);
  if (s.indexOf('nv:') !== 0) return null;
  var parts = s.slice(3).split('|');
  if (!parts[0]) return null;
  return {
    tmdbId: parts[0],
    type: parts[1] === 'tv' ? 'tv' : 'movie',
    se: parts[2] != null && parts[2] !== '' ? parseInt(parts[2], 10) : null,
    ep: parts[3] != null && parts[3] !== '' ? parseInt(parts[3], 10) : null
  };
}

function _episodes(detail) {
  var tmdbId = detail.id;
  var isTv = detail.type === 'tv';
  var eps = [];
  if (isTv) {
    var seasons = detail.seasons || [];
    for (var i = 0; i < seasons.length; i++) {
      var s = seasons[i];
      if (!s || !s.season_number) continue; // skip specials (season 0)
      var count = Math.min(parseInt(s.episode_count, 10) || 0, 100);
      for (var e = 1; e <= count; e++) {
        eps.push({
          id: s.season_number + '-' + e,
          title: 'S' + s.season_number + ' E' + e,
          number: e,
          season: s.season_number,
          url: _episodeUrl(tmdbId, 'tv', s.season_number, e)
        });
      }
    }
  }
  if (!eps.length) {
    eps.push({
      id: '0-0', title: detail.title || 'Movie', number: 1,
      url: _episodeUrl(tmdbId, 'movie', 0, 0)
    });
  }
  return eps;
}

function getDetail(url) {
  var p = _parseShow(url);
  if (!p) return Promise.resolve(null);
  return _tmdbJson('/' + p.type + '/' + encodeURIComponent(p.tmdbId), {
    append_to_response: 'external_ids'
  }).then(function (d) {
    var title = d.title || d.name || ('TMDB ' + p.tmdbId);
    var detail = {
      id: p.tmdbId,
      title: title,
      url: _showUrl(p.tmdbId, p.type),
      cover: _cover(d.poster_path),
      banner: _cover(d.backdrop_path),
      description: _trim(d.overview),
      status: 'unknown',
      genres: (d.genres || []).map(function (g) { return g.name; }),
      studios: (d.production_companies || []).map(function (c) { return c.name; }),
      cast: [],
      type: p.type === 'tv' ? 'tv' : 'movie',
      sourceId: SOURCE_ID,
      seasons: d.seasons || [],
      tmdbId: p.tmdbId,
      mediaType: p.type
    };
    var year = _year(d.release_date || d.first_air_date);
    if (year) detail.year = year;
    var score = _score(d.vote_average);
    if (score != null) detail.score = score;
    if (_trim(d.tagline)) detail.tagline = _trim(d.tagline);
    var imdb = d.external_ids && d.external_ids.imdb_id;
    if (imdb) detail.imdbId = imdb;
    detail.episodes = _episodes(detail);
    return detail;
  }).catch(function () { return null; });
}

function getEpisodes(url) {
  return getDetail(url).then(function (d) { return (d && d.episodes) || []; });
}

// ── plugin host ─────────────────────────────────────────────────────────────
// A plugin is one CommonJS file. `module.exports` is the only export path, so
// the source is wrapped in a function and handed a module object — the same
// thing Node does, without pulling a bundler into the runtime.
var _PLUGIN_CACHE = {};

function _shims() {
  if (typeof globalThis.console !== 'object' || !globalThis.console) {
    globalThis.console = { log: function () {}, error: function () {}, warn: function () {} };
  }
  // Plugins pass an AbortSignal to fetch for their own timeouts. The runtime's
  // fetch has no cancellation, so a stub keeps the call shape intact: the
  // request still runs, only the abort request is ignored.
  if (typeof globalThis.AbortController !== 'function') {
    globalThis.AbortController = function () {
      var self = this;
      this.signal = { aborted: false };
      this.abort = function () { self.signal.aborted = true; };
    };
  }
  if (typeof globalThis.setTimeout !== 'function') {
    globalThis.setTimeout = function () { return 0; };
    globalThis.clearTimeout = function () {};
  }
  if (typeof globalThis.SCRAPER_SETTINGS !== 'object' || !globalThis.SCRAPER_SETTINGS) {
    globalThis.SCRAPER_SETTINGS = {};
  }
}

function _cjs(source, name) {
  var module = { exports: {} };
  var fn = new Function('module', 'exports', 'require', source + '\n;return module.exports;');
  var fnRequire = function (id) {
    throw new Error('nuvio[' + name + ']: require(' + id + ') is not supported');
  };
  var exports = fn(module, module.exports, fnRequire);
  return exports || module.exports;
}

function _loadPlugin(plugin) {
  if (_PLUGIN_CACHE[plugin.id]) return _PLUGIN_CACHE[plugin.id];
  _shims();
  var url = PLUGIN_BASE + plugin.file;
  var p = fetch(url, { headers: { 'User-Agent': UA, Accept: 'text/plain' } })
    .then(function (r) {
      if (!r.ok) throw new Error('HTTP ' + r.status);
      return _cjs(r.body, plugin.id);
    });
  _PLUGIN_CACHE[plugin.id] = p;
  return p;
}

function _quality(raw) {
  var q = _trim(raw).toLowerCase();
  if (!q) return 'Auto';
  var m = /(\d{3,4})/.exec(q);
  if (m) return m[1] + 'p';
  if (q === 'auto' || q === 'hls') return 'Auto';
  return _trim(raw);
}

function _height(q) {
  var m = /(\d{3,4})/.exec(_trim(q));
  return m ? parseInt(m[1], 10) : 0;
}

// Nuvio's own "donate / support us" entries ride in the stream list. They are
// videos, so nothing else filters them out.
function _isDonation(s) {
  if (s.isDonation) return true;
  return /donate-support|supporter|craftlabdigital/i.test(
    String(s.url || '') + ' ' + String(s.provider || '') + ' ' + String(s.name || ''));
}

// These packs ship every language they can find — one title came back with 45
// English variants alone. The picker is unusable at that length and the list
// crosses the JS bridge as JSON, so keep English first and cap the rest.
var SUB_CAP = 15;

function _subtitles(list) {
  var seen = {};
  var english = [];
  var rest = [];
  for (var i = 0; i < (list || []).length; i++) {
    var x = list[i];
    if (!x || !x.url) continue;
    var lang = _trim(x.language || x.lang || 'und') || 'und';
    var key = lang + '|' + x.url;
    if (seen[key]) continue;
    seen[key] = 1;
    var sub = {
      url: x.url,
      lang: lang,
      label: _trim(x.name || x.label || 'Subtitle') || 'Subtitle',
      format: /\.vtt(\?|$)/i.test(x.url) ? 'vtt' : 'srt'
    };
    if (lang === 'en') english.push(sub);
    else rest.push(sub);
  }
  return english.concat(rest).slice(0, SUB_CAP);
}

function _toSource(s, pluginName) {
  if (!s) return null;
  var url = _trim(s.url);
  if (!/^https?:\/\//i.test(url) || _isDonation(s)) return null;
  var quality = _quality(s.quality);
  var hls = s.type === 'hls' || /\.m3u8(\?|$)/i.test(url);
  return {
    url: url,
    quality: quality,
    label: [pluginName, quality, hls ? 'HLS' : 'MP4'].join(' \u00B7 '),
    container: hls ? 'hls' : 'mp4',
    headers: s.headers || {},
    kind: 'unknown',
    audioLang: s.language || null,
    subtitles: _subtitles(s.subtitles)
  };
}

function _askPlugin(plugin, p) {
  return _loadPlugin(plugin).then(function (mod) {
    if (!mod || typeof mod.getStreams !== 'function') return [];
    var season = p.type === 'tv' ? (p.se || 1) : 0;
    var episode = p.type === 'tv' ? (p.ep || 1) : 0;
    return Promise.resolve(mod.getStreams(p.tmdbId, p.type, season, episode, {}))
      .then(function (list) {
        var out = [];
        for (var i = 0; i < (list || []).length; i++) {
          var src = _toSource(list[i], plugin.name);
          if (src) out.push(src);
        }
        return out;
      });
  }).catch(function () { return []; });
}

function getVideoSources(episodeUrl) {
  var p = _parseShow(episodeUrl);
  if (!p) return Promise.resolve([]);
  var jobs = [];
  for (var i = 0; i < PLUGINS.length; i++) {
    if (PLUGINS[i].types.indexOf(p.type) < 0) continue;
    jobs.push(_askPlugin(PLUGINS[i], p));
  }
  return Promise.all(jobs).then(function (lists) {
    var out = [];
    var seen = {};
    for (var i = 0; i < lists.length; i++) {
      for (var j = 0; j < lists[i].length; j++) {
        var s = lists[i][j];
        if (seen[s.url]) continue;
        seen[s.url] = 1;
        out.push(s);
      }
    }
    out.sort(function (a, b) { return _height(b.quality) - _height(a.quality); });
    return out;
  }).catch(function () { return []; });
}
