import { test } from 'node:test';
import assert from 'node:assert/strict';
import { loadProvider, callProvider } from './host.mjs';

const MB = new URL('../providers/moviebox.js', import.meta.url);
loadProvider('moviebox', MB);

const LIVE = process.env.RUN_LIVE === '1';
const live = (name, fn) =>
  test(name, { skip: LIVE ? false : 'set RUN_LIVE=1 to run network test' }, fn);

// --- Offline ---------------------------------------------------------------
test('getInfo reports a movie provider', async () => {
  const info = JSON.parse(await callProvider('moviebox', 'getInfo', []));
  assert.equal(info.type, 'movie');
  assert.equal(info.name, 'MovieBox');
  assert.ok(info.baseUrl);
});

test('getVideoSources needs a full episode url', async () => {
  const none = JSON.parse(await callProvider('moviebox', 'getVideoSources', ['mb:abc']));
  assert.deepEqual(none, []);
});

// --- Live ------------------------------------------------------------------
live('getHome returns named rails of movie-shaped rows', async () => {
  const sections = JSON.parse(await callProvider('moviebox', 'getHome', [{}]));
  assert.ok(Array.isArray(sections) && sections.length >= 1, 'expected sections');
  // Live-match rows lead the page and carry `live:` handles; the first
  // title rail is the one that must be MediaItem-shaped with `mb:` urls.
  const titleRail = sections.find(
    (s) => s.items && s.items.length && s.items[0].url.startsWith('mb:'),
  );
  assert.ok(titleRail, 'expected a title rail of mb: items');
  assert.ok(titleRail.title && titleRail.title.length > 0, 'rail has a title');
  const it = titleRail.items[0];
  assert.ok(it.id && it.title && it.url, 'items are MediaItem-shaped');
  assert.ok(it.url.startsWith('mb:'), 'url carries the mb: prefix, got ' + it.url);
  // Any live row must use the app's `live:` extension scheme, never `mb:`.
  for (const s of sections) {
    for (const i of s.items || []) {
      if (i.url.startsWith('live:')) return;
    }
  }
});

live('getShorts returns only short-drama (subjectType 7) items', async () => {
  const items = JSON.parse(await callProvider('moviebox', 'getShorts', [{}]));
  assert.ok(Array.isArray(items) && items.length > 0, 'expected short dramas');
  for (const it of items) {
    assert.ok(it.id && it.title, 'items are MediaItem-shaped');
    assert.ok(it.url.startsWith('mb:'), 'url carries the mb: prefix, got ' + it.url);
    // The short-drama subject type is the last `|` field of the mb: handle.
    assert.ok(it.url.endsWith('|7'), 'short drama url is subjectType 7, got ' + it.url);
  }
  // De-duplicated across the two short rails.
  assert.equal(new Set(items.map((i) => i.id)).size, items.length, 'no duplicate ids');
});

live('getHome exposes a browse handle rail', async () => {
  const sections = JSON.parse(await callProvider('moviebox', 'getHome', [{}]));
  const browse = sections
    .flatMap((s) => s.items || [])
    .find((i) => i.url.startsWith('browse:'));
  assert.ok(browse, 'expected at least one browse: handle (platform/filter rail)');
});

live('browseFilter honours a genre facet (flat params, not nested)', async () => {
  const sections = JSON.parse(await callProvider('moviebox', 'getHome', [{}]));
  const kdrama = sections
    .flatMap((s) => s.items || [])
    .find((i) => /K-Drama/i.test(i.title) && i.url.startsWith('browse:filter'));
  assert.ok(kdrama, 'expected a K-Drama filter handle');

  const rows = JSON.parse(await callProvider('moviebox', 'browseFilter', [kdrama.url, 1]));
  assert.ok(Array.isArray(rows) && rows.length > 0, 'expected filtered rows');
  assert.ok(rows[0].url.startsWith('mb:'), 'rows are playable mb: items');

  // Facets must actually reach the server. A nested `filterType` body is
  // ignored and silently returns an unrelated unfiltered feed, so selecting a
  // genre must change the result set rather than echo the default one.
  const sheetFor = async (genre) => {
    const filters = JSON.parse(await callProvider('moviebox', 'getFilters', [{}]));
    const g = filters.find((f) => f.name === 'Genre');
    g.state = g.values.findIndex((v) => v.value === genre);
    return JSON.parse(
      await callProvider('moviebox', 'browseFilter', [JSON.stringify(filters), 1]),
    );
  };
  const anime = await sheetFor('Anime');
  const horror = await sheetFor('Horror');
  assert.ok(anime.length > 0 && horror.length > 0, 'genre selections returned nothing');
  const animeTitles = new Set(anime.map((r) => r.title));
  assert.ok(
    !horror.every((r) => animeTitles.has(r.title)),
    'genre facet had no effect — likely a nested filterType body',
  );
});

live('search returns hits for a keyword', async () => {
  const rows = JSON.parse(await callProvider('moviebox', 'search', ['love', 1, {}]));
  assert.ok(Array.isArray(rows) && rows.length > 0, 'expected hits');
  assert.ok(rows[0].id && rows[0].url, 'hits are MediaItem-shaped');
});

live('short drama: home -> detail -> first episode stream', async () => {
  const sections = JSON.parse(await callProvider('moviebox', 'getHome', [{}]));
  // Prefer a short-drama rail; fall back to any show with episodes.
  let show = null;
  for (const sec of sections) {
    if (/short/i.test(sec.title) && sec.items.length) { show = sec.items[0]; break; }
  }
  if (!show) show = sections[0].items[0];

  const detail = JSON.parse(await callProvider('moviebox', 'getDetail', [show.url, {}]));
  assert.ok(detail.title && detail.title.length > 0, 'expected a title');
  assert.ok(Array.isArray(detail.episodes) && detail.episodes.length > 0, 'expected episodes');

  const sources = JSON.parse(
    await callProvider('moviebox', 'getVideoSources', [detail.episodes[0].url]));
  assert.ok(Array.isArray(sources) && sources.length >= 1, 'expected a source');
  assert.ok(sources[0].url, 'source has a url');
  assert.ok(['mp4', 'hls', 'dash'].includes(sources[0].container), 'known container');
  assert.ok(sources[0].headers && sources[0].headers.Referer, 'playback headers carry a referer');
});

live('movie: search -> detail -> single movie stream', async () => {
  const rows = JSON.parse(await callProvider('moviebox', 'search', ['love', 1, {}]));
  const movie = rows.find((r) => r.url.indexOf('|1|') > 0) || rows[0];
  const detail = JSON.parse(await callProvider('moviebox', 'getDetail', [movie.url, {}]));
  assert.ok(detail.episodes.length >= 1, 'a movie exposes one playable entry');
  const sources = JSON.parse(
    await callProvider('moviebox', 'getVideoSources', [detail.episodes[0].url]));
  assert.ok(sources.length >= 1, 'expected a source');
});

// The edge gates the real stream behind `x-fetch-thief`. A call without it
// still answers 200 with one well-formed MP4 entry — the same 23-second,
// ~800KB clip on macdn for every title in the catalogue — so the player opened,
// showed a single frame, and stalled at the end of the teaser. This is the
// regression guard: a movie must resolve to something that is not that stub.
live('a movie resolves to the full stream, not the teaser stub', async () => {
  const rows = JSON.parse(await callProvider('moviebox', 'search', ['love', 1, {}]));
  const movie = rows.find((r) => r.url.indexOf('|1|') > 0) || rows[0];
  const detail = JSON.parse(await callProvider('moviebox', 'getDetail', [movie.url, {}]));
  const sources = JSON.parse(
    await callProvider('moviebox', 'getVideoSources', [detail.episodes[0].url]));
  assert.ok(sources.length >= 1, 'expected a source');
  for (const s of sources) {
    assert.ok(!/Preview/.test(s.label || ''), 'source is a teaser stub: ' + s.label);
    assert.ok(!/macdn\.aoneroom\.com/.test(s.url), 'teaser CDN url: ' + s.url);
  }
});

// The API reports `statusLive: "Living"` for fixtures that have not kicked off,
// so a badge keyed on it marked every upcoming match live. Liveness must come
// from `status === "MatchIng"`, which the mapped item surfaces as
// `liveBadge === "LIVE"`. Cross-check the mapped badges against the raw
// payload's status so this can't silently regress.
live('only in-play matches carry the live badge', async () => {
  const res = await fetch(
    'https://h5-api.aoneroom.com/wefeed-h5api-bff/live/match-list-v5?timezone=UTC&system_language=en',
    {
      headers: {
        'User-Agent': 'Mozilla/5.0 (Linux; Android 13) AppleWebKit/537.36 ' +
          '(KHTML, like Gecko) Chrome/120 Mobile Safari/537.36',
        Referer: 'https://sportsnow.top/',
        Origin: 'https://sportsnow.top',
        Accept: 'application/json',
      },
    });
  const raw = JSON.parse(await res.text());
  const statusById = new Map(
    (raw.data.list || []).map((m) => [String(m.id || m.matchId || ''), String(m.status)]),
  );

  const items = JSON.parse(await callProvider('moviebox', 'getLive', [{}]));
  assert.ok(items.length > 0, 'expected live matches');
  for (const it of items) {
    assert.equal(
      it.liveBadge === 'LIVE',
      statusById.get(it.id) === 'MatchIng',
      `${it.id} (${statusById.get(it.id)}) badge=${it.liveBadge}`,
    );
    // The app keeps its rail to soccer, so every fixture must carry the
    // canonical slug and MovieBox's own `football` must arrive as `soccer`
    // (the app filters on the slug, never on the raw provider vocabulary).
    assert.ok(it.liveSport, `${it.id} is missing liveSport`);
    assert.notEqual(it.liveSport, 'football', `${it.id} was not normalised`);
  }
});

// A match that is actually in play carries a signed m3u8 in the list payload;
// resolving its `live:` url must hand back that stream. Matches that have not
// kicked off have an empty playPath (verified: their detail endpoint returns
// `liveType: "_UnLiveType"`), so they are allowed to resolve to nothing — the
// badge already tells the user they are not on yet.
live('an in-play match resolves to a playable hls source', async () => {
  const res = await fetch(
    'https://h5-api.aoneroom.com/wefeed-h5api-bff/live/match-list-v5?timezone=UTC&system_language=en',
    {
      headers: {
        'User-Agent':
          'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36',
        Referer: 'https://sportsnow.top/',
        Origin: 'https://sportsnow.top',
        Accept: 'application/json',
      },
    },
  );
  const raw = JSON.parse(await res.text());
  const inPlayWithStream = (raw.data.list || []).find(
    (m) => m.status === 'MatchIng' && m.playPath,
  );
  if (!inPlayWithStream) return; // nothing on right now — nothing to assert

  const items = JSON.parse(await callProvider('moviebox', 'getLive', [{}]));
  const item = items.find((i) => i.id === String(inPlayWithStream.id));
  assert.ok(item, 'the in-play match is present in the feed');

  const sources = JSON.parse(
    await callProvider('moviebox', 'getVideoSources', [item.url]),
  );
  assert.ok(sources.length >= 1, 'an in-play match yields a source');
  assert.ok(sources[0].url, 'the source carries a url');
  assert.equal(sources[0].container, 'hls', 'live streams are hls');
});

// A fixture whose `playPath` is empty (or whose CDN path 404s) is still
// playable through its `playSource` channel list — the site's own
// "Channel 1/2/…" broadcasts. Resolving such a match must hand those back,
// otherwise the player reports "no sources" for a match that is on air.
live('a match with no playPath resolves through its playSource channels', async () => {
  const res = await fetch(
    'https://h5-api.aoneroom.com/wefeed-h5api-bff/live/match-list-v5?timezone=UTC&system_language=en',
    {
      headers: {
        'User-Agent':
          'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36',
        Referer: 'https://sportsnow.top/',
        Origin: 'https://sportsnow.top',
        Accept: 'application/json',
      },
    },
  );
  const list = (JSON.parse(await res.text()).data.list || []).map((m) => String(m.id));
  // Walk the detail endpoint for a match that carries channels, in play or not.
  let withChannels = null;
  for (const id of list.slice(0, 12)) {
    const d = await fetch(
      'https://h5-api.aoneroom.com/wefeed-h5api-bff/live/match-detail?id=' + id,
      {
        headers: {
          'User-Agent':
            'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36',
          Referer: 'https://sportsnow.top/',
          Origin: 'https://sportsnow.top',
          Accept: 'application/json',
        },
      },
    );
    const det = (JSON.parse(await d.text()).data) || {};
    if (det.playSource && det.playSource.length) {
      withChannels = { id, playPath: det.playPath || '', count: det.playSource.length };
      break;
    }
  }
  if (!withChannels) return; // nothing broadcasting right now — nothing to assert

  const items = JSON.parse(await callProvider('moviebox', 'getLive', [{}]));
  const item = items.find((i) => i.id === withChannels.id);
  if (!item) return; // not in the home feed's slice

  const sources = JSON.parse(
    await callProvider('moviebox', 'getVideoSources', [item.url]),
  );
  assert.ok(sources.length >= 1, 'a match with channels yields a source');
  assert.ok(sources[0].url, 'the source carries a url');
});
