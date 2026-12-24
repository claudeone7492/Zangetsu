import { test } from 'node:test';
import assert from 'node:assert/strict';
import { loadProvider, callProvider } from './host.mjs';

const FT = new URL('../providers/framextv.js', import.meta.url);
loadProvider('framextv', FT);

const LIVE = process.env.RUN_LIVE === '1';
const live = (name, fn) => test(name, { skip: LIVE ? false : 'set RUN_LIVE=1 to run network test' }, fn);

// What the backend answers for every title and provider while it has no real
// stream: a 15-second promo. Playing it looks like the movie ended at once.
const BUMPER = JSON.stringify({
  success: true, provider: 'vega',
  sources: [{ url: 'https://edge2.framextv.app/bumper.m3u8', quality: '1080p', type: 'hls', server: 'Vega · Alpha', skipProxy: true }],
  subtitles: []
});

// A vidnest envelope for `https://cdn.example.test/hls/master.m3u8`, encrypted
// with the site's key — the offline stand-in for a resolver hit.
const ENVELOPE = {
  v: 2, n: 'framextv-test',
  d: '-EW1v_dv63VjqmzLzKkMaU9jwKmevTHFRCg_IR2qPCWR7t9Q3ea6lQX7_BOl5Rlr3K-Dx5W_oV7gKAzATNxf2sBrme6zNmEnsc575xhCY-R0sBuFABb3CPhgC2YDnHa-_Qu0IIFanL4ZucACgmi8p2fnLoCTct7nvvryCB_nIr5e2ZfufCHyFVq_F6KLFj8_-CxWOPh9OsmQZ3V4v_uCp7vOBw-fvmIcNISLR5vB0BOXzkLMdugqCfWfOMT6MBPa62yeM8aUpyrMi-3mhwbPrHdk-FG1IGjivyI0n5dOXSU9T5K0EUJaPRJfTVZ3Z5yQRI5PaCJ4H0TyCgX0RWeMBw'
};

function stubFetch(routes) {
  const original = globalThis.__fetch;
  globalThis.__fetch = async (src, url) => {
    for (const [needle, reply] of routes) {
      if (url.includes(needle)) {
        const status = reply.status || 200;
        const body = reply.body || '';
        return {
          ok: status >= 200 && status < 300, status, statusText: '', headers: {}, url, body,
          text: async () => body, json: async () => JSON.parse(body)
        };
      }
    }
    return { ok: false, status: 404, statusText: '', headers: {}, url, body: '', text: async () => '' };
  };
  return () => { globalThis.__fetch = original; };
}

function playlistDuration(text) {
  let total = 0;
  for (const m of text.matchAll(/#EXTINF:([\d.]+)/g)) total += parseFloat(m[1]);
  return total;
}

// --- Offline ---------------------------------------------------------------
test('getInfo reports a movie provider', async () => {
  const info = JSON.parse(await callProvider('framextv', 'getInfo', []));
  assert.equal(info.type, 'movie');
  assert.equal(info.name, 'frameXTV');
  assert.ok(info.baseUrl);
});

test('a bumper-only backend yields no sources', async () => {
  const restore = stubFetch([
    ['promox.vidnest.fun', { status: 502, body: 'bad gateway' }],
    ['/api/stream', { body: BUMPER }],
    ['/api/providers', { body: JSON.stringify({ providers: [] }) }]
  ]);
  try {
    const sources = JSON.parse(await callProvider('framextv', 'getVideoSources', ['movie:27205']));
    assert.deepEqual(sources, [], 'the 15-second bumper must never be offered as a source');
  } finally {
    restore();
  }
});

test('a vidnest envelope decrypts into a source', async () => {
  const restore = stubFetch([
    ['promox.vidnest.fun/flixhq/', { body: JSON.stringify(ENVELOPE) }],
    ['promox.vidnest.fun', { status: 502, body: 'bad gateway' }],
    ['/api/stream', { body: BUMPER }]
  ]);
  try {
    const sources = JSON.parse(await callProvider('framextv', 'getVideoSources', ['movie:27205']));
    assert.equal(sources.length, 1, 'only the decryptable resolver hit is a source');
    assert.equal(sources[0].url, 'https://cdn.example.test/hls/master.m3u8');
    assert.equal(sources[0].quality, '1080p');
    assert.equal(sources[0].container, 'hls');
    assert.match(sources[0].label, /vidnest/);
    assert.equal(sources[0].headers.Referer, 'https://ref.example.test/');
    assert.equal(sources[0].headers['User-Agent'], 'Fixture/1.0');
    assert.equal(sources[0].subtitles.length, 1);
  } finally {
    restore();
  }
});

// --- Live ------------------------------------------------------------------
live('search returns TMDB-keyed results', async () => {
  const rows = JSON.parse(await callProvider('framextv', 'search', ['inception', 1, {}]));
  assert.ok(Array.isArray(rows) && rows.length > 0, 'expected results');
  assert.ok(rows[0].id && rows[0].title && rows[0].url);
  assert.ok(/^(movie|tv|anime):/.test(rows[0].url), 'url carries a kind prefix, got ' + rows[0].url);
});

live('getHome returns named rails', async () => {
  const sections = JSON.parse(await callProvider('framextv', 'getHome', [{}]));
  assert.ok(Array.isArray(sections) && sections.length >= 1, 'expected sections');
  assert.ok(
    sections.every((s) => typeof s.title === 'string' && Array.isArray(s.items)),
    'each section is {title, items[]}');
});

live('movie: search -> detail -> playable sources', async () => {
  const rows = JSON.parse(await callProvider('framextv', 'search', ['inception', 1, {}]));
  const movie = rows.find((r) => r.url.startsWith('movie:')) || rows[0];
  const detail = JSON.parse(await callProvider('framextv', 'getDetail', [movie.url, {}]));
  assert.ok(detail.title && detail.title.length > 0, 'expected a title');
  assert.ok(Array.isArray(detail.episodes) && detail.episodes.length > 0, 'expected episodes');
  const sources = JSON.parse(
    await callProvider('framextv', 'getVideoSources', [detail.episodes[0].url]));
  assert.ok(Array.isArray(sources) && sources.length >= 1, 'expected sources');
  assert.ok(sources[0].url, 'source has a url');
  assert.ok(['hls', 'mp4', 'unknown'].includes(sources[0].container), 'known container');
  assert.ok(!/bumper/i.test(sources[0].url), 'the bumper is not a source, got ' + sources[0].url);
  if (sources[0].container === 'hls') {
    const m3u8 = await (await fetch(sources[0].url, { headers: sources[0].headers })).text();
    assert.ok(/#EXTM3U/.test(m3u8), 'hls master should start with #EXTM3U, got: ' + m3u8.slice(0, 120));
    assert.ok(!/bumper/i.test(m3u8), 'manifest is not the bumper');
    // A bumper is a single 15-second segment; the title's own playlist is
    // minutes long, so follow a master's first variant and time it.
    const variant = m3u8.split('\n').map((l) => l.trim())
      .find((l) => l && !l.startsWith('#'));
    const media = /#EXT-X-STREAM-INF/.test(m3u8) && variant
      ? await (await fetch(new URL(variant, sources[0].url).toString(), { headers: sources[0].headers })).text()
      : m3u8;
    const seconds = playlistDuration(media);
    if (seconds > 0) {
      assert.ok(seconds > 60, 'playlist should run longer than the 15s bumper, got ' + seconds + 's');
    }
  }
});

live('tv: detail lists episodes across seasons', async () => {
  const rows = JSON.parse(await callProvider('framextv', 'search', ['game of thrones', 1, {}]));
  const show = rows.find((r) => r.url.startsWith('tv:')) || rows[0];
  const detail = JSON.parse(await callProvider('framextv', 'getDetail', [show.url, {}]));
  assert.ok(Array.isArray(detail.episodes) && detail.episodes.length > 0, 'expected episodes');
  assert.ok(detail.episodes[0].url.includes(':'), 'episode url carries season:episode');
});

live('getHome leads with the hero, then every rail', async () => {
  const sections = JSON.parse(await callProvider('framextv', 'getHome', [{}]));
  assert.ok(sections.length >= 5, 'expected several rails');
  assert.equal(sections[0].title, 'Featured');
  assert.ok(sections[0].items.length === 1, 'hero is a single item');
});

live('getFilters is built from the API genre list', async () => {
  const filters = JSON.parse(await callProvider('framextv', 'getFilters', []));
  const names = filters.map((f) => f.name);
  assert.deepEqual(names, ['Type', 'Genre', 'Year', 'Sort']);
  const genre = filters.find((f) => f.name === 'Genre');
  assert.ok(genre.values.length > 5, 'genre list came from /api/genres');
});

live('browseFilter maps a sheet selection to /api/discover', async () => {
  const selection = JSON.stringify([
    { name: 'Type', values: [{ name: 'TV Shows', value: 'tv' }], state: 0 },
    { name: 'Genre', values: [{ name: 'Animation', value: '16' }], state: 0 },
    { name: 'Sort', values: [{ name: 'Popularity', value: 'popularity' }], state: 0 }
  ]);
  const rows = JSON.parse(await callProvider('framextv', 'browseFilter', [selection, 1]));
  assert.ok(rows.length > 0, 'expected discover results');
  assert.ok(rows.every((r) => /^(movie|tv|anime):/.test(r.url)), 'urls carry a kind');
});

live('popular pages the trending feed', async () => {
  const p1 = JSON.parse(await callProvider('framextv', 'popular', [{ dateRange: 7, page: 1 }]));
  const p2 = JSON.parse(await callProvider('framextv', 'popular', [{ dateRange: 7, page: 2 }]));
  assert.ok(p1.length > 0 && p2.length > 0, 'both pages answer');
  assert.notEqual(p1[0].id, p2[0].id, 'page 2 differs from page 1');
});
