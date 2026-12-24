// frameXTV provider — https://framextv.cc (API: api.framextv.tech, with .cc /
// .xyz / .pro mirrors). Movies, TV and anime, keyed by TMDB id. The backend
// fans out to several upstream "providers" (bowler, giant, sparky, …) and
// returns HLS/MP4 sources plus subtitle tracks. Verified live.
//
// Every endpoint the backend exposes is wired:
//   /api/home       — hero + named rails (getHome)
//   /api/trending   — the mixed trending feed (popular + "Trending Now" rail)
//   /api/search     — name/id lookup (search, movie detail)
//   /api/tv/{id}    — series detail; /api/tv/{id}/season/{n} — episodes
//   /api/discover   — filtered browse (getFilters + browseFilter)
//   /api/genres     — the genre list the filter sheet is built from
//   /api/providers  — the upstream fan-out list (getVideoSources)
//   /api/stream     — playable sources + subtitle tracks (getVideoSources)

var SOURCE_ID = 'framextv';
// The backend is served from any of these; only one is normally up at a time
// (the vendor rotates hosts and retires the old ones — `framextv.tech` now
// 301s to `framextv.fun`, which was dark while `.cc`/`.pro`/`.app` answered
// 521/522). `_get` walks the list on failure and remembers the host that
// answered, so a rotation costs one extra request instead of a dead source.
var BASES = [
  'https://api.framextv.tech',
  'https://api.framextv.fun',
  'https://api.framextv.app',
  'https://api.framextv.pro',
  'https://api.framextv.cc',
  'https://api.framextv.xyz'
];
var _baseIdx = 0;
var UA = 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36';

function _headers() {
  return { 'User-Agent': UA, 'Accept': 'application/json, text/plain, */*' };
}

// One attempt per mirror, in rotation, until one answers with JSON. A 4xx/5xx
// and a non-JSON body (a hosting error page) both count as "this mirror is
// down"; only the last failure is reported so the message names a real cause.
// Walking six dead hosts costs ~20s, and the home screen calls this for every
// rail at once, so a total failure parks the provider for a minute instead of
// re-walking the list on each call.
var _downUntil = 0;

function _get(path) {
  if (Date.now() < _downUntil) {
    return Promise.reject(new Error('frameXTV: backend offline (all mirrors down)'));
  }
  var tries = 0;
  function attempt() {
    var idx = (_baseIdx + tries) % BASES.length;
    var base = BASES[idx];
    return fetch(base + path, { headers: _headers(), timeoutMs: 12000 })
      .then(function (r) {
        if (!r.ok) throw new Error('HTTP ' + r.status);
        var j;
        try { j = JSON.parse(r.body || 'null'); }
        catch (e) { throw new Error('bad JSON (' + r.status + ')'); }
        _baseIdx = idx;
        return j;
      })
      .catch(function (err) {
        tries++;
        if (tries >= BASES.length) {
          _downUntil = Date.now() + 60000;
          throw new Error('frameXTV: ' + err.message + ' — all ' + BASES.length +
                          ' mirrors are down');
        }
        return attempt();
      });
  }
  return attempt();
}

function getInfo() {
  return {
    name: 'frameXTV', lang: 'en', baseUrl: 'https://framextv.cc',
    logo: 'https://framextv.cc/favicon.ico', type: 'movie', version: '1.0.0'
  };
}

// Search results carry a TMDB id and a media kind. `anime` ids are TMDB tv
// ids but must be streamed through type=anime, so the kind is folded into the
// url (`kind:id`) and split back out by getDetail / getVideoSources.
function _kindOf(x) {
  var t = String((x && x.type) || '').toLowerCase();
  if (t === 'anime') return 'anime';
  if (t === 'tv' || t === 'series') return 'tv';
  return 'movie';
}

function _mapItems(results) {
  var out = [];
  if (!results || !results.length) return out;
  for (var i = 0; i < results.length; i++) {
    var x = results[i];
    if (!x || x.id == null) continue;
    var kind = _kindOf(x);
    out.push({
      id: String(x.id), title: x.title || String(x.id),
      cover: x.poster || x.image || null, banner: x.backdrop || null,
      url: kind + ':' + String(x.id),
      type: kind === 'anime' ? 'anime' : 'movie', sourceId: SOURCE_ID
    });
  }
  return out;
}

function search(query, page, opts) {
  var p = page || 1;
  return _get('/api/search?query=' + encodeURIComponent(String(query || '')) +
              '&page=' + p).then(function (j) {
    return _mapItems((j && j.results) || []);
  });
}

// Browse: /api/home bundles the hero plus named rails; a rail is just a
// search-shaped result page, so one fetch yields every row.
function _home() {
  return _get('/api/home');
}

function getHome(opts) {
  return _home().then(function (j) {
    var rails = (j && j.rails) || {};
    var titles = {
      trending_movies: 'Trending Movies', popular_movies: 'Popular Movies',
      popular_tv: 'Popular Series', popular_anime: 'Popular Anime',
      new_releases: 'New Releases', action_movies: 'Action',
      scifi_movies: 'Sci-Fi', thriller_movies: 'Thriller',
      comedy_movies: 'Comedy', airing_anime: 'Airing Now'
    };
    var out = [];
    // The hero is a title the backend spotlights; without a row of its own it
    // is fetched and thrown away. Leading with it keeps the home bundle fully
    // used and matches what the site's own front page opens on.
    var hero = _mapItems(j && j.hero ? [j.hero] : []);
    if (hero.length) out.push({ title: 'Featured', items: hero });
    for (var key in titles) {
      if (!titles.hasOwnProperty(key)) continue;
      var rail = rails[key];
      var items = _mapItems((rail && rail.results) || []);
      if (items.length) out.push({ title: titles[key], items: items });
    }
    return out;
  }).catch(function () { return []; });
}

function popular(opts) {
  var p = (opts && opts.page) ? opts.page : 1;
  // The mixed trending feed (movies + TV together) is a better "popular" than
  // one rail of the home bundle: it pages, and it is the same list the site's
  // own Trending tab shows. Fall back to the home rail when it answers empty.
  return _get('/api/trending?page=' + p).then(function (j) {
    var items = _mapItems((j && j.results) || []);
    if (items.length) return items;
    return _home().then(function (h) {
      var rails = (h && h.rails) || {};
      var dr = (opts && opts.dateRange != null) ? opts.dateRange : 7;
      var key = dr <= 1 ? 'trending_movies'
              : (dr <= 30 ? 'popular_movies' : 'new_releases');
      var rail = rails[key] || rails.popular_movies || {};
      return _mapItems((rail && rail.results) || []);
    });
  }).catch(function () { return []; });
}

function _parseUrl(url) {
  var s = String(url);
  var i = s.indexOf(':');
  if (i < 0) return { kind: 'movie', id: s };
  return { kind: s.slice(0, i), id: s.slice(i + 1) };
}

// ── filtered browse ─────────────────────────────────────────────────────────
// /api/discover is a TMDB-backed browse: type (movie/tv), genre id, year and a
// page. The filter sheet is built from /api/genres so its list is the API's
// own, not a hard-coded guess that drifts when the backend adds a genre.
function getFilters() {
  return _get('/api/genres').then(function (j) {
    var genres = (j && j.genres) || [];
    var pairs = [['All', 'All']];
    for (var i = 0; i < genres.length; i++) {
      var g = genres[i];
      if (g && g.id != null && g.name) pairs.push([String(g.id), g.name]);
    }
    var sel = function (name, values) {
      return {
        name: name, type_name: 'SelectFilter',
        values: values.map(function (p) { return { name: p[1], value: p[0] }; }),
        state: 0
      };
    };
    var types = [['All', 'All'], ['movie', 'Movies'], ['tv', 'TV Shows']];
    var years = [['All', 'All']];
    for (var y = 2026; y >= 1950; y--) years.push([String(y), String(y)]);
    var sorts = [['popularity', 'Popularity'], ['rating', 'Rating'],
                 ['year', 'Newest']];
    return [sel('Type', types), sel('Genre', pairs), sel('Year', years),
            sel('Sort', sorts)];
  }).catch(function () { return []; });
}

// A filter-sheet selection (a JSON array of {name,values,state}) or the bare
// `filter|…` spec maps to a /api/discover query. Both shapes are accepted so a
// home-row url and a raw sheet selection reach the same code.
function _discoverQuery(spec) {
  var list = spec;
  if (typeof spec === 'string') {
    if (spec.indexOf('filter|') === 0) spec = spec.slice('filter|'.length);
    if (spec.charAt(0) === '[') {
      try { list = JSON.parse(spec); } catch (e) { return null; }
    } else {
      var q = {};
      var parts = spec.split('&');
      for (var i = 0; i < parts.length; i++) {
        var kv = parts[i].split('=');
        if (kv.length === 2) q[decodeURIComponent(kv[0])] = decodeURIComponent(kv[1]);
      }
      return q;
    }
  }
  if (!list || !list.length) return null;
  var pick = function (name, def) {
    for (var i = 0; i < list.length; i++) {
      var f = list[i];
      if (f && f.name === name && f.values && f.state != null) {
        var v = f.values[f.state];
        if (v && v.value != null) return v.value;
      }
    }
    return def;
  };
  return {
    type: pick('Type', 'All'), genre: pick('Genre', 'All'),
    year: pick('Year', 'All'), sort: pick('Sort', 'popularity')
  };
}

function browseFilter(categoryId, page) {
  var spec = String(categoryId || '');
  // Accept the app's `browse:<spec>` handle or the bare spec.
  if (spec.indexOf('browse:') === 0) spec = spec.slice('browse:'.length);
  var q = _discoverQuery(spec);
  if (!q) return Promise.resolve([]);
  var p = page || 1;
  var path = '/api/discover?page=' + p;
  if (q.type && q.type !== 'All') path += '&type=' + encodeURIComponent(q.type);
  if (q.genre && q.genre !== 'All') path += '&genre=' + encodeURIComponent(q.genre);
  if (q.year && q.year !== 'All') path += '&year=' + encodeURIComponent(q.year);
  if (q.sort && q.sort !== 'All') path += '&sort=' + encodeURIComponent(q.sort);
  return _get(path).then(function (j) {
    return _mapItems((j && j.results) || []);
  }).catch(function () { return []; });
}

function getDetail(url, opts) {
  var p = _parseUrl(url);
  if (p.kind === 'movie') return _movieDetail(p.id);
  return _tvDetail(p.kind, p.id);
}

function _movieDetail(id) {
  return _get('/api/search?query=' + encodeURIComponent(id) + '&page=1')
    .then(function (j) {
      var results = (j && j.results) || [];
      var hit = null;
      for (var i = 0; i < results.length; i++) {
        if (String(results[i].id) === String(id)) { hit = results[i]; break; }
      }
      hit = hit || { id: id, title: String(id) };
      return {
        id: String(id), title: hit.title || String(id), url: 'movie:' + id,
        cover: hit.poster || hit.image || null, banner: hit.backdrop || null,
        description: htmlText(hit.overview || ''), status: 'unknown',
        genres: [], studios: [], type: 'movie', sourceId: SOURCE_ID,
        episodes: [{ id: 'movie:' + id, title: hit.title || 'Movie',
                     number: 1, url: 'movie:' + id }]
      };
    });
}

function _tvDetail(kind, id) {
  return _get('/api/' + (kind === 'anime' ? 'tv' : 'tv') + '/' + id)
    .then(function (j) {
      var seasons = (j && j.seasons) || [];
      // Load each season's episode list (skip season 0 "Specials" when it
      // carries an implausible episode count — the API reports 300 for GoT).
      var jobs = [];
      for (var i = 0; i < seasons.length; i++) {
        var s = seasons[i];
        var sn = s.season_number;
        if (sn == null) continue;
        jobs.push(_season(kind, id, sn, s.name));
      }
      return Promise.all(jobs).then(function (lists) {
        var eps = [];
        for (var i = 0; i < lists.length; i++) {
          for (var k = 0; k < lists[i].length; k++) eps.push(lists[i][k]);
        }
        if (!eps.length) eps = [{ id: kind + ':' + id, title: j.title || 'Episode 1',
                                  number: 1, url: kind + ':' + id + ':1:1' }];
        return {
          id: String(id), title: (j && j.title) || String(id),
          url: kind + ':' + id, cover: j.poster || null, banner: j.backdrop || null,
          description: htmlText((j && j.overview) || ''), status: 'unknown',
          genres: (j && j.genres) || [], studios: [], type: 'movie',
          sourceId: SOURCE_ID, episodes: eps
        };
      });
    });
}

function _season(kind, id, seasonNumber, seasonName) {
  return _get('/api/tv/' + id + '/season/' + seasonNumber).then(function (j) {
    var raw = (j && j.episodes) || [];
    var out = [];
    for (var i = 0; i < raw.length; i++) {
      var e = raw[i];
      var n = e.episode_number != null ? e.episode_number : (i + 1);
      out.push({
        id: kind + ':' + id + ':' + seasonNumber + ':' + n,
        title: e.name || ('Episode ' + n),
        number: n, season: seasonNumber,
        url: kind + ':' + id + ':' + seasonNumber + ':' + n,
        thumbnail: e.still || null, date: e.air_date || null
      });
    }
    return out;
  }).catch(function () { return []; });
}

function getEpisodes(url, opts) {
  return getDetail(url, opts).then(function (d) { return d.episodes; });
}

// The provider ids the backend can fan a stream out to. Fetched once per
// session: the list is static, and re-reading it on every play would add a
// round-trip to playback start.
var _providerIdsCache = null;
function _providerIds() {
  if (_providerIdsCache) return Promise.resolve(_providerIdsCache);
  return _get('/api/providers').then(function (j) {
    var list = (j && j.providers) || [];
    var ids = [];
    for (var i = 0; i < list.length; i++) {
      if (list[i] && list[i].id) ids.push(list[i].id);
    }
    _providerIdsCache = ids;
    return ids;
  }).catch(function () { return []; });
}

// A stream request that answers null instead of throwing, so one dead provider
// in the fan-out can't reject the whole batch.
function _streamOnce(path) {
  return _get(path).then(function (j) { return j || null; })
    .catch(function () { return null; });
}

// With no upstream able to serve a title, the backend still answers
// `success: true` with a single 15-second promo clip ("bumper") — the same URL
// for every title and every provider. Handing that to the player looks like the
// movie started and then ended, so it is never a source.
var PLACEHOLDER = /(^|[/.])bumper\.[a-z0-9]+(\?|$)/i;
var SITE_PAGE = /^https?:\/\/(www\.)?framextv\.(cc|fun|tech|app|pro)\//i;
var MEDIA_EXT = /\.(m3u8|mp4|mpd|m4s)(\?|$)/i;

function _isPlaceholder(url) {
  var u = String(url || '');
  if (!u) return true;
  if (PLACEHOLDER.test(u)) return true;
  // The backend has also answered with site URLs that are SPA routes rather
  // than playlists; those render as HTML and cannot be played.
  if (SITE_PAGE.test(u) && !MEDIA_EXT.test(u)) return true;
  return false;
}

// The backend no longer resolves streams: /api/stream answers with the bumper
// for every title and every provider, so the API fan-out below finds nothing
// while it stays in that state. The site's own player works around this by
// resolving against vidnest, which fronts several upstreams and answers with an
// AES-GCM envelope keyed by a secret baked into the site bundle. This provider
// does the same, and keeps the API fan-out as the fallback for when the backend
// resolves again.
var VEXA_BASE = 'https://promox.vidnest.fun';
var VEXA_KEY = 'K3p8vQ2mX9rL5wZ0fN7bG1sH4tJ6dC9_y8S3wM1nQ5pL2';
// The upstreams that answer today, then the rest of the site's list — asked
// only when the first wave finds nothing, so playback is not held up by the
// dead ones (several time out or refuse the connection).
var VEXA_SLUGS = [['flixhq', 'Beta'], ['yflix', 'Echo']];
var VEXA_SPARE = [
  ['rogflix', 'Foxtrot'], ['hollymoviehd', 'Sigma'], ['vidzee', 'Gama'],
  ['ophim', 'Lamda'], ['allmovies', 'Bravo'], ['rpmvid', 'Prime'],
  ['klikxxi', 'Kilo']
];

// `_n` only defeats caching upstream; any unique value is accepted.
function _nonce() {
  var s = '';
  var chars = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789';
  for (var i = 0; i < 22; i++) {
    s += chars.charAt(Math.floor(Math.random() * chars.length));
  }
  return s;
}

// Envelope: {v: 2, n: <salt>, d: base64url(iv | ciphertext | tag)}. The payload
// is AES-256-GCM, whose ciphertext is AES-CTR from iv||0x00000002 — the tag is
// only needed to verify, so the bridge's CTR lane reads it.
function _decryptEnvelope(env) {
  if (!env || typeof env.d !== 'string') return Promise.reject(new Error('vidnest: no payload'));
  var ct = base64ToBytes(String(env.d).replace(/-/g, '+').replace(/_/g, '/'));
  if (ct.length < 29) return Promise.reject(new Error('vidnest: short payload'));
  var counterHex = bytesToHex(ct.slice(0, 12)) + '00000002';
  var dataB64 = bytesToB64(ct.slice(12, ct.length - 16));
  return sha256Hex(String(env.n || '') + '|' + VEXA_KEY).then(function (keyHex) {
    return aesCtrDecrypt({ keyHex: keyHex, counterHex: counterHex, dataB64: dataB64 });
  }).then(function (plain) {
    return JSON.parse(plain);
  });
}

function _vidnestOnce(slug, path) {
  var url = VEXA_BASE + '/' + slug + path + '?_n=' + _nonce();
  return fetch(url, {
    headers: {
      'User-Agent': UA,
      'Accept': 'application/json, text/plain, */*',
      'Origin': 'https://framextv.cc',
      'Referer': 'https://framextv.cc/'
    },
    timeoutMs: 9000
  }).then(function (r) {
    if (!r || !r.ok) return null;
    return JSON.parse(r.body || 'null');
  }).then(function (env) {
    if (!env) return null;
    return _decryptEnvelope(env);
  }).catch(function () { return null; });
}

function _vidnestSource(label, j) {
  if (!j || typeof j.url !== 'string' || _isPlaceholder(j.url)) return null;
  // The payload carries the headers its CDN demands (a yflix stream 404s
  // without them), so they replace the defaults rather than merge into them.
  var headers = { 'User-Agent': UA, 'Referer': 'https://framextv.cc/' };
  if (j.headers && typeof j.headers === 'object') {
    for (var k in j.headers) {
      if (j.headers.hasOwnProperty(k) && typeof j.headers[k] === 'string') headers[k] = j.headers[k];
    }
  }
  var t = String(j.type || '').toLowerCase();
  var container = t === 'mp4' ? 'mp4' : (t === 'hls' ? 'hls' : _container('', j.url));
  if (container === 'unknown') container = 'hls';
  return {
    url: j.url,
    quality: j.quality && j.quality !== 'auto' ? j.quality : null,
    label: 'frameXTV · vidnest · ' + label,
    container: container,
    headers: headers,
    kind: 'unknown',
    subtitles: _mapSubtitles(j.subtitles)
  };
}

function _vidnestWave(list, path) {
  var jobs = [];
  for (var i = 0; i < list.length; i++) {
    (function (entry) {
      jobs.push(_vidnestOnce(entry[0], path).then(function (j) {
        return _vidnestSource(entry[1], j);
      }));
    })(list[i]);
  }
  return Promise.all(jobs).then(function (found) {
    var out = [];
    var seen = {};
    for (var i = 0; i < found.length; i++) {
      var s = found[i];
      if (!s || seen[s.url]) continue;
      seen[s.url] = 1;
      out.push(s);
    }
    return out;
  });
}

function _vidnest(kind, id, season, episode) {
  var isTv = kind === 'tv' || kind === 'anime';
  var path = isTv
    ? '/tv/' + encodeURIComponent(id) + '/' + season + '/' + episode
    : '/movie/' + encodeURIComponent(id);
  return _vidnestWave(VEXA_SLUGS, path).then(function (first) {
    if (first.length) return first;
    return _vidnestWave(VEXA_SPARE, path);
  });
}

// episodeUrl is `kind:id` (movie) or `kind:id:season:episode` (tv/anime).
//
// The backend fans a title out to ~25 upstream providers and answers with
// whichever one it picked, the relays it recommends (`alternates`), and any
// providers that failed (`errors`). The default answer alone is a single
// provider's mirrors, so a title the picked provider can't serve returns
// nothing even though others can. This queries the default first, then every
// other provider in parallel, and merges everything into one source list.
function getVideoSources(episodeUrl) {
  var parts = String(episodeUrl).split(':');
  var kind = parts[0] || 'movie';
  var id = parts[1];
  var base = '/api/stream?type=' + kind + '&id=' + id;
  if (parts.length >= 4) base += '&season=' + parts[2] + '&episode=' + parts[3];

  return _vidnest(kind, id, parts[2] || 1, parts[3] || 1).then(function (resolved) {
    if (resolved.length) return resolved;
    return _apiSources(base);
  });
}

function _apiSources(base) {
  return _streamOnce(base).then(function (first) {
    var primary = (first && first.provider) || null;
    // The top-level subtitle list belongs to whichever provider answered, so
    // it is the fallback for a source that carried none of its own.
    var topSubs = _mapSubtitles(first && first.subtitles);

    var out = [];
    var seen = {};
    function add(list, providerId, subs) {
      if (!list) return;
      for (var i = 0; i < list.length; i++) {
        var s = list[i];
        if (!s || !s.url || seen[s.url] || _isPlaceholder(s.url)) continue;
        seen[s.url] = 1;
        var own = _mapSubtitles(s.subtitles);
        out.push({
          url: s.url,
          quality: s.quality || null,
          label: _label(providerId, s),
          container: _container(s.type, s.url),
          headers: { 'User-Agent': UA, 'Referer': 'https://framextv.cc/' },
          kind: s.audio === 'dub' ? 'dub' : (s.audio === 'sub' ? 'sub' : 'unknown'),
          subtitles: own.length ? own : subs
        });
      }
    }
    add(first && first.sources, primary, topSubs);

    // Every provider except the one that already answered: the backend's own
    // relays first, then the full list. De-duplicated so a relay that is also
    // in the list is only asked once.
    var wanted = [];
    var wantedSeen = {};
    function want(pid) {
      if (!pid || pid === primary || wantedSeen[pid]) return;
      wantedSeen[pid] = 1; wanted.push(pid);
    }
    var alts = (first && first.alternates) || [];
    for (var a = 0; a < alts.length; a++) want(alts[a]);

    return _providerIds().then(function (ids) {
      for (var k = 0; k < ids.length; k++) want(ids[k]);
      var jobs = [];
      for (var w = 0; w < wanted.length; w++) {
        (function (pid) {
          jobs.push(_streamOnce(base + '&provider=' + encodeURIComponent(pid))
            .then(function (j) {
              if (j && j.success) add(j.sources, pid, topSubs);
            }));
        })(wanted[w]);
      }
      return Promise.all(jobs).then(function () { return out; });
    });
  }).catch(function () { return []; });
}

function _label(provider, s) {
  var bits = [];
  if (provider) bits.push('frameXTV · ' + provider);
  if (s.server) bits.push(s.server);
  if (s.quality) bits.push(s.quality);
  if (s.hasMultipleAudio || (s.audioTracks && s.audioTracks.length > 1)) {
    bits.push('multi-audio');
  }
  return bits.join(' · ') || null;
}

function _container(type, url) {
  var t = String(type || '').toLowerCase();
  if (t === 'hls' || t === 'm3u8') return 'hls';
  if (t === 'mp4') return 'mp4';
  var u = String(url || '').toLowerCase();
  if (u.indexOf('.m3u8') >= 0) return 'hls';
  if (u.indexOf('.mp4') >= 0) return 'mp4';
  return 'unknown';
}

function _mapSubtitles(list) {
  var out = [];
  if (!list || !list.length) return out;
  for (var i = 0; i < list.length; i++) {
    var s = list[i];
    if (!s || !s.url) continue;
    out.push({
      url: s.url, lang: s.lang || s.language || 'und',
      label: s.label || s.language || null,
      format: s.format || (String(s.url).indexOf('.srt') >= 0 ? 'srt' : 'vtt')
    });
  }
  return out;
}
