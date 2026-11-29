// Nuvio Live Sports provider — the public Nuvio sports addon.
//
// The addon exposes a Stremio catalog and stream API:
//   /catalog/tv/<catalog>.json  -> fixtures, one entry per match/channel/replay
//   /meta/tv/<id>.json          -> detail for a catalog entry
//   /stream/tv/<id>.json        -> direct mirrors
//
// It covers every sport (not just football), 24/7 linear networks and replays.
// Streams carry their own auth in `behaviorHints.proxyHeaders.request` — a CDN
// that expects `wideiptv.top`, `ok.ru` or `fawanews.sc` as the referer rejects
// the addon's own origin, so those headers have to travel with the source into
// both the player and the downloader. Some sources are a player page
// (`externalUrl`, e.g. CDNLiveTV) and have to be decoded to an m3u8 first.

var BASE = 'https://nuviosports.xyz';
var SOURCE_ID = 'nuviotv';
var UA = 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36';

var SPORTS = [
  'football', 'cricket', 'basketball', 'motorsport', 'hockey', 'baseball',
  'mma', 'golf', 'tennis', 'rugby', 'american_football', 'darts', 'college',
  'other'
];

// Every catalog the addon's manifest advertises, minus the per-league replay
// sub-feeds (their items are all in `nuvio_sports_replays` and the per-sport
// replay feeds). Fetching them all is one parallel round-trip per catalog and
// the result is memoised for the session.
var CATALOGS = [
  'nuvio_sports_live',
  'nuvio_sports_upcoming',
  'nuvio_sports_networks',
  'nuvio_sports_replays'
].concat(SPORTS.map(function (s) { return 'nuvio_sports_' + s; }));

var _catalogPromise = null;

function _headers() {
  return {
    'User-Agent': UA,
    'Accept': 'application/json',
    'Referer': BASE + '/'
  };
}

function _getJson(path) {
  return fetch(BASE + path, { headers: _headers() }).then(function (r) {
    if (!r.ok) throw new Error('nuvio: HTTP ' + r.status);
    return r.body || '{}';
  }).then(function (body) { return JSON.parse(body); });
}

function _text(url) {
  return fetch(url, { headers: _headers() }).then(function (r) {
    if (!r.ok) throw new Error('nuvio: HTTP ' + r.status);
    return r.body || '';
  });
}

function _cleanName(raw) {
  return String(raw || '')
    .replace(/^[\s\u{1F534}\u23F1\uFE0F]*LIVE\s*:\s*/iu, '')
    .replace(/^[\s\u23F1\uFE0F]+/u, '')
    .replace(/^\u23EA\s*/u, '')
    .replace(/^\u{1F4FA}\s*/u, '')
    .replace(/[\u{E0000}-\u{E007F}]/gu, '')
    .replace(/\s+/g, ' ')
    .trim();
}

function _query(poster, key) {
  var m = new RegExp('[?&]' + key + '=([^&]*)').exec(String(poster || ''));
  if (!m) return '';
  try {
    return decodeURIComponent(m[1].replace(/\+/g, ' '));
  } catch (e) {
    return m[1];
  }
}

function _league(meta) {
  var desc = String(meta.description || '');
  var m = /League:\s*([^\n\r]+)/i.exec(desc);
  if (m) return m[1].trim();
  return _query(meta.poster, 'lg');
}

function _category(meta) {
  var desc = String(meta.description || '');
  var m = /Category:\s*([^\n\r]+)/i.exec(desc);
  if (m) return m[1].trim();
  var g = (meta.genres || [])[0];
  return g ? String(g) : '';
}

function _sport(meta) {
  var text = [
    (meta.genres || []).join(' '),
    _query(meta.poster, 'cat'),
    _category(meta)
  ].join(' ').toLowerCase();
  if (/american[ _-]?football|nfl/.test(text)) return 'american_football';
  if (/football|soccer/.test(text)) return 'soccer';
  if (/cricket/.test(text)) return 'cricket';
  if (/basketball|nba/.test(text)) return 'basketball';
  if (/motor|formula|f1|nascar/.test(text)) return 'motorsport';
  if (/hockey|nhl/.test(text)) return 'hockey';
  if (/baseball|mlb/.test(text)) return 'baseball';
  if (/mma|boxing|ufc/.test(text)) return 'mma';
  if (/golf/.test(text)) return 'golf';
  if (/tennis|atp|wta/.test(text)) return 'tennis';
  if (/rugby/.test(text)) return 'rugby';
  if (/darts/.test(text)) return 'darts';
  if (/college|ncaa/.test(text)) return 'college';
  if (/network|live tv/.test(text)) return 'networks';
  return 'other';
}

function _startMs(meta) {
  var t = Date.parse(meta.released || '');
  return isNaN(t) ? null : t;
}

function _isReplay(meta, catalogs) {
  if (catalogs && catalogs['nuvio_sports_replays']) return true;
  for (var id in catalogs) {
    if (Object.prototype.hasOwnProperty.call(catalogs, id) && id.indexOf('_replays') >= 0) return true;
  }
  var name = String(meta.name || '');
  var desc = String(meta.description || '');
  return /^\u23EA/.test(name) || /Replay/i.test(desc);
}

function _isNetwork(meta, catalogs) {
  if (catalogs && catalogs['nuvio_sports_networks']) return true;
  var name = String(meta.name || '');
  return /^\u{1F4FA}/u.test(name) && /24\/7/i.test(String(meta.releaseInfo || ''));
}

function _badge(meta, start, isReplay, isNetwork) {
  if (isReplay || isNetwork) return null;
  if (/^(\u{1F534}|\u{1F534}\uFE0F)?\s*LIVE/i.test(String(meta.name || '')) ||
      String(meta.releaseInfo || '').toUpperCase() === 'LIVE') {
    return 'LIVE';
  }
  if (start == null) return null;
  var sec = Math.floor((start - Date.now()) / 1000);
  if (sec <= 0) return 'LIVE';
  var mins = Math.ceil(sec / 60);
  if (mins < 60) return 'in ' + mins + 'm';
  var hours = Math.floor(mins / 60);
  var rem = mins % 60;
  return 'in ' + hours + 'h' + (rem ? ' ' + rem + 'm' : '');
}

function _map(meta, catalogs) {
  if (!meta || !meta.id) return null;
  var title = _cleanName(meta.name);
  if (!title) return null;
  var league = _league(meta);
  var channel = _query(meta.poster, 'ch');
  var start = _startMs(meta);
  var replay = _isReplay(meta, catalogs);
  var network = _isNetwork(meta, catalogs);
  var item = {
    id: meta.id,
    title: title,
    cover: meta.poster || meta.background || null,
    banner: meta.background || null,
    url: 'nuviotv:' + meta.id,
    type: 'movie',
    sourceId: SOURCE_ID,
    liveBadge: _badge(meta, start, replay, network),
    liveSport: _sport(meta)
  };
  if (start != null) item.liveStartMs = start;
  var info = [league, channel].filter(Boolean).join(' \u00B7 ');
  if (!info && network) info = '24/7 Live Network';
  if (!info && replay) info = 'Replay';
  if (info) item.liveInfo = info;
  if (league) item.genres = [league];
  if (meta.description) item.description = String(meta.description);
  return item;
}

function _loadCatalog(id) {
  return _getJson('/catalog/tv/' + id + '.json').then(function (d) {
    return { id: id, metas: (d && d.metas) || [] };
  }).catch(function () {
    return { id: id, metas: [] };
  });
}

/// Every catalog entry, de-duplicated by id and tagged with the catalogs that
/// returned it. One entry per match/channel/replay, with `meta` kept so
/// getDetail can build a detail page without another round-trip.
function _catalog() {
  if (_catalogPromise) return _catalogPromise;
  _catalogPromise = Promise.all(CATALOGS.map(_loadCatalog)).then(function (groups) {
    var byId = {};
    var order = [];
    for (var i = 0; i < groups.length; i++) {
      var group = groups[i];
      for (var j = 0; j < group.metas.length; j++) {
        var meta = group.metas[j];
        if (!meta || !meta.id) continue;
        var entry = byId[meta.id];
        if (!entry) {
          entry = { meta: meta, catalogs: {} };
          byId[meta.id] = entry;
          order.push(meta.id);
        }
        entry.catalogs[group.id] = 1;
        // A richer copy (from a per-sport feed) wins over a sparse one.
        if ((meta.genres || []).length || !(entry.meta.genres || []).length) {
          entry.meta = meta;
        }
      }
    }
    return order.map(function (id) { return byId[id]; });
  });
  return _catalogPromise;
}

function _idOf(url) {
  var s = String(url || '');
  return s.indexOf('nuviotv:') === 0 ? s.slice(8) : s;
}

function getInfo() {
  return {
    name: 'Nuvio Live Sports', lang: 'en', baseUrl: BASE,
    logo: BASE + '/logo.png', type: 'movie', version: '1.1.0'
  };
}

function _section(title, items) {
  return { title: title, items: items.slice(0, 60) };
}

function getHome() {
  return _catalog().then(function (entries) {
    var live = [], soon = [], networks = [], replays = [];
    for (var i = 0; i < entries.length; i++) {
      var entry = entries[i];
      var item = _map(entry.meta, entry.catalogs);
      if (!item) continue;
      if (_isNetwork(entry.meta, entry.catalogs)) networks.push(item);
      else if (_isReplay(entry.meta, entry.catalogs)) replays.push(item);
      else if (item.liveBadge === 'LIVE') live.push(item);
      else soon.push(item);
    }
    var out = [];
    if (live.length) out.push(_section('Live Now', live));
    if (soon.length) out.push(_section('Upcoming', soon));
    if (networks.length) out.push(_section('24/7 Channels', networks));
    if (replays.length) out.push(_section('Replays', replays));
    return out;
  }).catch(function () { return []; });
}

/// Live fixtures and the upcoming schedule, every sport. Replays and linear
/// channels are not fixtures; they live on Home/search instead.
function getLive() {
  return _catalog().then(function (entries) {
    var live = [], soon = [];
    for (var i = 0; i < entries.length; i++) {
      var entry = entries[i];
      if (_isReplay(entry.meta, entry.catalogs) ||
          _isNetwork(entry.meta, entry.catalogs)) {
        continue;
      }
      var item = _map(entry.meta, entry.catalogs);
      if (!item) continue;
      if (item.liveBadge === 'LIVE') live.push(item);
      else soon.push(item);
    }
    return live.concat(soon);
  }).catch(function () { return []; });
}

function popular() {
  return getLive();
}

function search(query) {
  var q = String(query || '').toLowerCase().trim();
  if (!q) return Promise.resolve([]);
  return _catalog().then(function (entries) {
    var out = [];
    for (var i = 0; i < entries.length && out.length < 60; i++) {
      var item = _map(entries[i].meta, entries[i].catalogs);
      if (!item) continue;
      var hay = (item.title + ' ' + (item.liveInfo || '') + ' ' +
        (item.description || '')).toLowerCase();
      if (hay.indexOf(q) >= 0) out.push(item);
    }
    return out;
  }).catch(function () { return []; });
}

function _detail(meta, catalogs) {
  var item = _map(meta, catalogs);
  if (!item) return null;
  var ep = { id: item.url, title: item.title, number: 1, url: item.url };
  return {
    id: item.url, title: item.title, url: item.url, cover: item.cover,
    banner: item.banner,
    description: item.description || item.liveInfo || 'Live sports',
    status: 'unknown', genres: item.genres, studios: [],
    type: 'movie', sourceId: SOURCE_ID, episodes: [ep]
  };
}

function getDetail(url) {
  var id = _idOf(url);
  return _catalog().then(function (entries) {
    for (var i = 0; i < entries.length; i++) {
      if (String(entries[i].meta.id) === id) {
        return _detail(entries[i].meta, entries[i].catalogs);
      }
    }
    // A handle from an older screen may name an item no current catalog page
    // returned. The addon's meta endpoint resolves any id it ever published.
    return _getJson('/meta/tv/' + encodeURIComponent(id) + '.json').then(function (d) {
      return _detail((d && d.meta) || null, {});
    }).catch(function () { return null; });
  }).catch(function () { return null; });
}

function getEpisodes(url) {
  return getDetail(url).then(function (d) { return d ? d.episodes : []; });
}

// ── streams ─────────────────────────────────────────────────────────────────
// Stream objects carry the CDN's own auth under
// `behaviorHints.proxyHeaders.request` (User-Agent / Referer / Origin). Using
// the addon's origin instead is what made a large share of mirrors 403 in the
// player and in downloads. `externalUrl` is a player page, not a file.

function _has(obj, key) {
  return Object.prototype.hasOwnProperty.call(obj, key);
}

function _streamHeaders(s) {
  var hints = s.behaviorHints || {};
  var proxy = hints.proxyHeaders || hints.headers || null;
  var req = proxy && (proxy.request || proxy.headers || proxy);
  var h = {};
  var hasUa = false;
  var hasReferer = false;
  if (req && typeof req === 'object') {
    for (var k in req) {
      if (!_has(req, k) || req[k] == null) continue;
      h[k] = String(req[k]);
      if (/^user-agent$/i.test(k)) hasUa = true;
      if (/^referer$/i.test(k)) hasReferer = true;
    }
  }
  if (!hasUa) h['User-Agent'] = UA;
  // Only streams with no declared headers get the addon referer. A CDN with
  // its own shield is stricter than the addon, not looser.
  if (!hasReferer && !req) {
    h['Referer'] = BASE + '/';
    h['Origin'] = BASE;
  }
  return h;
}

function _container(url) {
  var u = String(url || '').toLowerCase();
  if (u.indexOf('.mpd') >= 0) return 'unknown'; // no dash enum; isDash sniffs the url
  if (u.indexOf('.mp4') >= 0) return 'mp4';
  return 'hls';
}

function _quality(s) {
  var q = String(s.resolution || s.quality || '');
  var m = /(\d{3,4})/.exec(q);
  if (m) return m[1] + 'p';
  var u = q.toUpperCase();
  if (u === '4K' || u === 'UHD') return '2160p';
  if (u === 'FHD') return '1080p';
  if (u === 'HD') return '720p';
  if (u === 'SD') return '480p';
  return q || null;
}

function _label(s) {
  var title = String(s.title || '').split('\n')[0];
  return [s.name || 'Stream', title].filter(Boolean).join(' \u00B7 ');
}

function _source(url, s) {
  return {
    url: url,
    quality: _quality(s),
    label: _label(s),
    container: _container(url),
    headers: _streamHeaders(s),
    kind: 'unknown',
    subtitles: []
  };
}

function _isDonation(url) {
  return /nuviosports\.xyz\/donate/i.test(String(url || ''));
}

// --- CDNLiveTV player pages ------------------------------------------------
// Their player page assembles the signed m3u8 from base64 fragments. The same
// technique the CDNLiveTV provider uses, copied here so a Nuvio network item
// does not depend on another source being installed.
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

function _decodePlayer(html) {
  var m = String(html).match(
    /var\s+[A-Za-z0-9_]+\s*=\s*((?:[A-Za-z0-9_]+\([A-Za-z0-9_]+\)\s*\+?\s*)+);/
  );
  if (!m) return null;
  var calls = m[1].match(/[A-Za-z0-9_]+\([A-Za-z0-9_]+\)/g) || [];
  var out = '';
  for (var i = 0; i < calls.length; i++) {
    var vn = calls[i].replace(/.*\(([A-Za-z0-9_]+)\)/, '$1');
    var vm = String(html).match(
      new RegExp('var\\s+' + vn + "\\s*=\\s*'([^']*)'")
    );
    if (vm) out += _b64Str(vm[1]);
  }
  return out.indexOf('.m3u8') >= 0 ? out : null;
}

function _resolveCdnLive(playerUrl, s) {
  function attempt(url) {
    return _text(url).then(function (html) {
      var stream = _decodePlayer(html);
      return stream ? [_source(stream, s)] : [];
    });
  }
  return attempt(playerUrl).then(function (out) {
    if (out.length) return out;
    // The token is bound to the host that minted it; try the mirror.
    var alt = playerUrl.indexOf('cdnlivetv.tv') >= 0
      ? playerUrl.replace('cdnlivetv.tv', 'cdnlivetv.is')
      : playerUrl.replace('cdnlivetv.is', 'cdnlivetv.tv');
    return attempt(alt);
  }).catch(function () { return []; });
}

function _fromExtracted(list, s) {
  var out = [];
  for (var i = 0; i < (list || []).length; i++) {
    var x = list[i];
    if (!x || !x.url) continue;
    out.push({
      url: x.url,
      quality: x.quality || _quality(s),
      label: _label(s),
      container: x.container || _container(x.url),
      headers: x.headers || _streamHeaders(s),
      kind: x.kind || 'unknown',
      audioLang: x.audioLang || null,
      subtitles: x.subtitles || []
    });
  }
  return out;
}

function _resolveExternal(url, s) {
  if (_isDonation(url)) return Promise.resolve([]);
  if (/cdnlivetv\.(tv|is)/i.test(url)) return _resolveCdnLive(url, s);
  if (typeof extractVideo === 'function') {
    return Promise.resolve(extractVideo(url, {})).then(function (list) {
      return _fromExtracted(list, s);
    }).catch(function () { return []; });
  }
  return Promise.resolve([]);
}

function getVideoSources(episodeUrl) {
  var id = _idOf(episodeUrl);
  return _getJson('/stream/tv/' + encodeURIComponent(id) + '.json').then(function (d) {
    var streams = (d && d.streams) || [];
    // Highest score first; the addon already orders them, but a merged
    // channel fallback can arrive after a preferred mirror.
    streams.sort(function (a, b) { return (b.score || 0) - (a.score || 0); });
    var jobs = [];
    var seen = {};
    for (var i = 0; i < streams.length && jobs.length < 30; i++) {
      var s = streams[i];
      if (!s) continue;
      // A TikTok entry here is a photo-slideshow playlist of PNGs, not a
      // video. Playing or downloading it produces garbage, so let the real
      // mirrors (ok.ru / direct HLS) win.
      if (s.isTikTok) continue;
      if (s.url) {
        if (seen[s.url]) continue;
        seen[s.url] = 1;
        jobs.push(Promise.resolve([_source(s.url, s)]));
        continue;
      }
      var ext = s.externalUrl;
      if (!ext || _isDonation(ext) || seen[ext]) continue;
      seen[ext] = 1;
      jobs.push(_resolveExternal(ext, s));
    }
    return Promise.all(jobs).then(function (lists) {
      var out = [];
      for (var i = 0; i < lists.length; i++) {
        for (var j = 0; j < lists[i].length; j++) out.push(lists[i][j]);
      }
      return out.slice(0, 30);
    });
  }).catch(function () { return []; });
}
