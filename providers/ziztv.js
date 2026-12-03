// ZiZ TV provider — https://ziztv.com
//
// ZiZ TV is a Flutter app and a Laravel web app for African short dramas. The
// app does not embed a third-party player: it calls the same public JSON API
// the web front uses, and the API returns Cloudflare Stream signed HLS URLs
// for the episodes a viewer is allowed to play.
//
//   GET /api/home                         → featured + 14 named rails
//   GET /api/dramas?page=N                → full catalogue (32 titles)
//   GET /api/search-dramas?query=&page=   → search
//   GET /api/fetch-drama-by-id?drama_id=  → drama + every episode
//   GET /api/category                     → genre/country names
//
// Each episode carries `is_locked`, `stream_uid`, and `video_file_url`. Free
// episodes have a `video_file_url` (Cloudflare Stream HLS); locked episodes
// have `video_file_url: null` and a `coins_to_unlock` price, so this provider
// only lists the free episodes. The signed URLs expire in about two hours, so
// getVideoSources re-fetches the drama instead of storing the URL.
//
// URLs carry what the next call needs: a show is `ziz:<drama_id>` and an
// episode is `ziz:<drama_id>|<episode_id>`. Verified live 2026-12-03.

var SOURCE_ID = 'ziztv';
var SITE = 'https://ziztv.com';
var API = SITE + '/api';
var LANG = 'en';
var UA = 'Mozilla/5.0 (Linux; Android 10; K) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/147.0.0.0 Mobile Safari/537.36';

function _headers() {
  return {
    'User-Agent': UA,
    'Accept': 'application/json',
    'Referer': SITE + '/'
  };
}

function _get(path) {
  return fetch(API + path, { headers: _headers() }).then(function (r) {
    if (!r.ok) throw new Error('ZiZ TV HTTP ' + r.status);
    var j;
    try { j = JSON.parse(r.body || 'null'); }
    catch (e) { throw new Error('ZiZ TV: bad JSON'); }
    if (!j || Number(j.status) !== 1) {
      throw new Error('ZiZ TV: ' + ((j && j.message) || 'bad response'));
    }
    return j.data;
  });
}

// ── mapping ─────────────────────────────────────────────────────────────────
function _showUrl(id) {
  return 'ziz:' + id;
}

function _episodeUrl(dramaId, episodeId) {
  return 'ziz:' + dramaId + '|' + episodeId;
}

function _mapDrama(d) {
  if (!d || d.id == null) return null;
  return {
    id: String(d.id),
    title: d.name || ('ZiZ Drama ' + d.id),
    url: _showUrl(d.id),
    cover: d.cover_image_url || d.cover_thumbnail_url || null,
    banner: null,
    description: htmlText(d.description || ''),
    status: d.coming_soon ? 'upcoming' : 'unknown',
    genres: [],
    studios: [],
    type: 'movie',
    sourceId: SOURCE_ID
  };
}

function _mapDramas(list) {
  var out = [];
  for (var i = 0; i < (list || []).length; i++) {
    var m = _mapDrama(list[i]);
    if (m) out.push(m);
  }
  return out;
}

// ── home / catalogue ────────────────────────────────────────────────────────
function getHome(opts) {
  return _get('/home').then(function (d) {
    var out = [];
    if (d && d.featured_dramas && d.featured_dramas.length) {
      out.push({ title: 'Featured', items: _mapDramas(d.featured_dramas) });
    }
    var sections = (d && d.sections) || [];
    for (var i = 0; i < sections.length; i++) {
      var s = sections[i];
      var items = _mapDramas(s.dramas);
      if (items.length) out.push({ title: s.title || 'ZiZ TV', items: items });
    }
    return out;
  }).catch(function () { return []; });
}

function getShorts(opts) {
  return _get('/dramas?page=1').then(function (first) {
    var all = (first.data || []).slice();
    var pages = first.last_page || 1;
    var reqs = [];
    for (var p = 2; p <= pages; p++) {
      reqs.push(_get('/dramas?page=' + p).then(function (d) {
        return d.data || [];
      }).catch(function () { return []; }));
    }
    return Promise.all(reqs).then(function (rest) {
      for (var i = 0; i < rest.length; i++) all = all.concat(rest[i]);
      var out = [], seen = {};
      for (var j = 0; j < all.length; j++) {
        var m = _mapDrama(all[j]);
        if (m && !seen[m.id]) { seen[m.id] = 1; out.push(m); }
      }
      return out;
    });
  }).catch(function () { return []; });
}

// ── search ──────────────────────────────────────────────────────────────────
function search(query, page, opts) {
  var q = String(query || '').trim();
  if (!q) return Promise.resolve([]);
  var p = page || 1;
  var path = '/search-dramas?query=' + encodeURIComponent(q) + '&page=' + p;
  return _get(path).then(function (d) {
    return _mapDramas(d.data || []);
  }).catch(function () { return []; });
}

// ── detail / episodes ───────────────────────────────────────────────────────
function _parseShow(url) {
  var s = String(url || '');
  var i = s.indexOf(':');
  if (i >= 0) s = s.slice(i + 1);
  return s.split('|')[0];
}

function _parseEpisode(url) {
  var s = String(url || '');
  var i = s.indexOf(':');
  if (i >= 0) s = s.slice(i + 1);
  var parts = s.split('|');
  return { dramaId: parts[0], episodeId: parts[1] };
}

var _categoriesPromise = null;

function _categories() {
  if (_categoriesPromise) return _categoriesPromise;
  _categoriesPromise = _get('/category').then(function (list) {
    var m = {};
    for (var i = 0; i < (list || []).length; i++) {
      var c = list[i];
      if (c && c.id != null) m[c.id] = c.name;
    }
    return m;
  }).catch(function () {
    _categoriesPromise = null;
    return {};
  });
  return _categoriesPromise;
}

function getDetail(url, opts) {
  var id = _parseShow(url);
  if (!id) return Promise.reject(new Error('ZiZ TV: missing drama id'));
  return _get('/fetch-drama-by-id?drama_id=' + encodeURIComponent(id))
    .then(function (d) {
      var dr = (d && d.drama) || null;
      if (!dr) throw new Error('ZiZ TV: drama not found');
      return _categories().then(function (cats) {
        var genres = [];
        var ids = dr.category_ids || [];
        for (var i = 0; i < ids.length; i++) {
          if (cats[ids[i]]) genres.push(cats[ids[i]]);
        }
        var eps = [];
        var list = dr.episodes || [];
        for (var j = 0; j < list.length; j++) {
          var e = list[j];
          // Locked episodes have no playable URL; listing them would dead-end
          // in the player, so only free episodes are offered.
          if (e.is_locked || !e.video_file_url) continue;
          eps.push({
            id: String(e.id),
            title: 'Episode ' + (e.episode_no != null ? e.episode_no : (j + 1)),
            number: e.episode_no != null ? e.episode_no : (j + 1),
            url: _episodeUrl(dr.id, e.id),
            thumbnail: e.thumbnail_url || null
          });
        }
        return {
          id: String(dr.id),
          title: dr.name || ('ZiZ Drama ' + dr.id),
          url: _showUrl(dr.id),
          cover: dr.cover_image_url || dr.cover_thumbnail_url || null,
          banner: null,
          description: htmlText(dr.description || ''),
          status: dr.coming_soon ? 'upcoming' : 'unknown',
          genres: genres,
          studios: [],
          type: 'movie',
          sourceId: SOURCE_ID,
          episodes: eps
        };
      });
    });
}

function getEpisodes(url, opts) {
  return getDetail(url, opts).then(function (d) { return d.episodes; });
}

// ── streams ─────────────────────────────────────────────────────────────────
// episodeUrl is `ziz:<drama_id>|<episode_id>`. The detail response is re-read
// because the Cloudflare Stream token is short-lived.
function getVideoSources(episodeUrl) {
  var p = _parseEpisode(episodeUrl);
  if (!p.dramaId || !p.episodeId) return Promise.resolve([]);
  return _get('/fetch-drama-by-id?drama_id=' + encodeURIComponent(p.dramaId))
    .then(function (d) {
      var list = (d && d.drama && d.drama.episodes) || [];
      for (var i = 0; i < list.length; i++) {
        var e = list[i];
        if (String(e.id) !== String(p.episodeId)) continue;
        if (e.is_locked || !e.video_file_url) return [];
        return [{
          url: e.video_file_url,
          quality: 'HD',
          label: 'Episode ' + (e.episode_no != null ? e.episode_no : ''),
          container: 'hls',
          headers: { 'User-Agent': UA, 'Referer': SITE + '/' },
          kind: 'unknown',
          subtitles: []
        }];
      }
      return [];
    }).catch(function () { return []; });
}

// ── info ────────────────────────────────────────────────────────────────────
function getInfo() {
  return {
    name: 'ZiZ TV', lang: LANG, baseUrl: SITE,
    logo: SITE + '/assets/img/favicon.png', type: 'movie', version: '1.0.0'
  };
}
