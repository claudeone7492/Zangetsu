import { test } from 'node:test';
import assert from 'node:assert/strict';
import { loadProvider, callProvider } from './host.mjs';

const RS = new URL('../providers/nollywood.js', import.meta.url);
loadProvider('nollywood', RS);

const LIVE = process.env.RUN_LIVE === '1';
const live = (name, fn) =>
  test(name, { skip: LIVE ? false : 'set RUN_LIVE=1 to run network test' }, fn);

// --- Offline ---------------------------------------------------------------
test('getInfo reports a movie provider', async () => {
  const info = JSON.parse(await callProvider('nollywood', 'getInfo', []));
  assert.equal(info.type, 'movie');
  assert.equal(info.name, 'Nollywood');
  assert.ok(info.baseUrl);
});

test('getVideoSources needs a full episode url', async () => {
  const none = JSON.parse(await callProvider('nollywood', 'getVideoSources', ['nl:abc']));
  assert.deepEqual(none, []);
});

// --- Live ------------------------------------------------------------------
live('search returns African-keyed results', async () => {
  const rows = JSON.parse(await callProvider('nollywood', 'search', ['Maurice Sam', 1, {}]));
  assert.ok(Array.isArray(rows) && rows.length > 0, 'expected results');
  assert.ok(rows[0].id && rows[0].title && rows[0].url);
  assert.ok(rows[0].url.startsWith('nl:'), 'url carries the nl: prefix, got ' + rows[0].url);
});

live('getHome returns named rails', async () => {
  const sections = JSON.parse(await callProvider('nollywood', 'getHome', [{}]));
  assert.ok(Array.isArray(sections) && sections.length >= 1, 'expected sections');
  assert.ok(
    sections.every((s) => typeof s.title === 'string' && Array.isArray(s.items)),
    'each section is {title, items[]}');
  assert.ok(
    sections.some((s) => s.title === 'Nollywood Movies' || s.title === 'Nollywood'),
    'expected an African rail');
});

live('show: search -> detail -> playable episode', async (t) => {
  const rows = JSON.parse(await callProvider('nollywood', 'search', ['Nollywood', 1, {}]));
  assert.ok(rows.length > 0, 'expected a search hit');
  let detail = null;
  let sources = [];
  // Playback rights move around; walk a few hits until one resolves instead of
  // pinning the test to a single title.
  for (const row of rows.slice(0, 8)) {
    const d = JSON.parse(await callProvider('nollywood', 'getDetail', [row.url, {}]));
    if (!d || !Array.isArray(d.episodes) || !d.episodes.length) continue;
    const s = JSON.parse(
      await callProvider('nollywood', 'getVideoSources', [d.episodes[0].url]));
    if (s.length) { detail = d; sources = s; break; }
  }
  assert.ok(detail, 'expected at least one playable title in the first 8 hits');
  assert.ok(detail.title && detail.title.length > 0, 'expected a title');
  assert.ok(sources[0].url, 'source has a url');
  assert.ok(['mp4', 'hls', 'dash'].includes(sources[0].container),
    'expected a video container, got ' + sources[0].container);
  // Ask for one byte so the check proves the CDN serves the file without
  // downloading the whole episode. Some regions/CI IPs get a 426/428/429 edge
  // block; that is a CDN policy answer, not a resolution failure.
  const head = await fetch(sources[0].url, {
    method: 'GET',
    headers: { ...sources[0].headers, Range: 'bytes=0-1' },
  });
  if ([426, 428, 429].includes(head.status)) {
    t.diagnostic('CDN edge blocked this test host with ' + head.status +
      '; resolved URL is ' + sources[0].url);
    return;
  }
  assert.ok(head.status === 200 || head.status === 206,
    'expected 200/206 from the CDN, got ' + head.status);
  assert.match(String(head.headers.get('content-type') || ''), /video|octet-stream/);
});

live('getShorts returns a deduped drama feed', async () => {
  const list = JSON.parse(await callProvider('nollywood', 'getShorts', [{}]));
  assert.ok(Array.isArray(list) && list.length > 0, 'expected a non-empty feed');
  assert.ok(list.every((m) => m.id && m.title && m.url && m.url.startsWith('nl:')),
    'every short is a playable nl: item');
  const ids = list.map((m) => m.id);
  assert.equal(new Set(ids).size, ids.length, 'no duplicates');
});
