// KissKH provider — https://kisskh.co
//
// KissKH carries Asian dramas (Chinese, Korean, Thai, Japanese) with English
// subtitles, including the short-drama catalogue MovieBox sources from it. The
// site's own web client reads a small public JSON API:
//   GET /api/DramaList/Search?q=&type=0        → [{ id, title, thumbnail, ... }]
//   GET /api/DramaList/Drama/<id>?isq=false    → subject + episodes[]
//   GET /api/DramaList/Episode/<epId>.png?…    → { Video, ThirdParty, Type }
//
// A show's `episodes[]` entries are `{ id, number, sub }` where `number` is the
// episode number (it can be fractional for specials) and `sub` is a subtitle
// count — the subtitle text lives in a separate `/api/DramaList/Sub/` call, so
// the player gets no captions from here. `Video` is a direct MP4/HLS URL;
// `ThirdParty` is an embed that has to go through extractVideo().
//
// Every request asks the host for a solve first (`browser: true`). kisskh.co
// sits behind a Cloudflare interstitial that blocks plain HTTP from anything
// that doesn't run JS, which is why the API answers an HTML challenge page
// instead of JSON on a cold fetch. The app's WebView solver sets cf_clearance,
// and the same clearance is then reused for the rest of the session.
//
// URLs: a show is `kk:<id>` and an episode is `kk:<id>|<epId>|<number>`.

var SOURCE_ID = 'kisskh';
var SITE = 'https://kisskh.co';
var UA = 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36';

function _headers() {
  return {
    'User-Agent': UA,
    'Accept': 'application/json, text/plain, */*',
    'Referer': SITE + '/',
    'Origin': SITE
  };
}

function _getJson(path) {
  return fetch(SITE + path, {
    headers: _headers(),
    browser: true,
    timeoutMs: 25000
  }).then(function (r) {
    var body = r.body || '';
    // A Cloudflare challenge answers 200/403 with HTML; JSON.parse would throw
    // an unhelpful syntax error, so name the real cause instead.
    if (body.charAt(0) !== '[' && body.charAt(0) !== '{') {
      throw new Error('KissKH: blocked by Cloudflare (' + r.status + ')');
    }
    return JSON.parse(body);
  });
}

function getInfo() {
  return {
    name: 'KissKH', lang: 'en', baseUrl: SITE,
    logo: SITE + '/favicon.ico', type: 'movie', version: '1.0.0'
  };
}

function _showUrl(id) { return 'kk:' + id; }

function _parse(url) {
  var s = String(url || '');
  var i = s.indexOf(':');
  if (i >= 0) s = s.slice(i + 1);
  var parts = s.split('|');
  return { id: parts[0], epId: parts[1], number: parts[2] };
}

function _mapShow(s) {
  if (!s || s.id == null) return null;
  return {
    id: String(s.id),
    title: s.title || String(s.id),
    cover: s.thumbnail || null,
    url: _showUrl(s.id),
    type: 'movie',
    sourceId: SOURCE_ID
  };
}

function search(query, page, opts) {
  var q = String(query || '').trim();
  if (!q || (page || 1) > 1) return Promise.resolve([]);
  return _getJson('/api/DramaList/Search?q=' + encodeURIComponent(q) + '&type=0')
    .then(function (list) {
      var out = [];
      for (var i = 0; i < (list || []).length; i++) {
        var m = _mapShow(list[i]);
        if (m) out.push(m);
      }
      return out;
    })
    .catch(function () { return []; });
}

function getDetail(url, opts) {
  var p = _parse(url);
  if (!p.id) return Promise.resolve(null);
  return _getJson('/api/DramaList/Drama/' + encodeURIComponent(p.id) + '?isq=false')
    .then(function (d) {
      if (!d || d.id == null) return null;
      var raw = d.episodes || [];
      raw.sort(function (a, b) { return (a.number || 0) - (b.number || 0); });
      var eps = [];
      for (var i = 0; i < raw.length; i++) {
        var e = raw[i];
        if (!e || e.id == null) continue;
        eps.push({
          id: String(e.id),
          title: 'Episode ' + e.number,
          number: e.number,
          url: _showUrl(p.id) + '|' + e.id + '|' + e.number
        });
      }
      return {
        id: String(d.id),
        title: d.title || String(d.id),
        url: _showUrl(d.id),
        cover: d.thumbnail || null,
        description: htmlText(d.description || ''),
        status: d.status || 'unknown',
        genres: d.type ? [String(d.type)] : [],
        studios: d.country ? [String(d.country)] : [],
        type: 'movie',
        sourceId: SOURCE_ID,
        episodes: eps
      };
    });
}

function getEpisodes(url, opts) {
  return getDetail(url, opts).then(function (d) { return (d && d.episodes) || []; });
}

// `ts` is the resume timestamp in milliseconds and `time` the resume position
// in seconds; both are 0 for a fresh start. `kkey` is left empty — the web
// client only fills it for locked episodes, and an empty value is what it
// sends for everything else.
function getVideoSources(episodeUrl) {
  var p = _parse(episodeUrl);
  if (!p.epId) return Promise.resolve([]);
  var path = '/api/DramaList/Episode/' + encodeURIComponent(p.epId) + '.png' +
    '?err=false&ts=0&time=0&kkey=';
  return _getJson(path).then(function (d) {
    d = d || {};
    var out = [];
    if (d.Video) {
      out.push({
        url: d.Video,
        quality: null,
        label: p.number ? ('Episode ' + p.number) : null,
        container: _container(d.Video),
        headers: { 'User-Agent': UA, 'Referer': SITE + '/' },
        kind: 'unknown',
        subtitles: []
      });
    }
    if (d.ThirdParty) {
      return extractVideo(d.ThirdParty, {
        headers: { 'User-Agent': UA, 'Referer': SITE + '/' }
      }).then(function (extra) {
        return out.concat(extra || []);
      }).catch(function () { return out; });
    }
    return out;
  }).catch(function () { return []; });
}

function _container(url) {
  var u = String(url || '').toLowerCase();
  if (u.indexOf('.m3u8') >= 0) return 'hls';
  if (u.indexOf('.mp4') >= 0) return 'mp4';
  return 'unknown';
}
