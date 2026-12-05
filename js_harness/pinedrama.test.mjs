import { test } from 'node:test';
import assert from 'node:assert/strict';
import { loadProvider, callProvider } from './host.mjs';

const RS = new URL('../providers/pinedrama.js', import.meta.url);
loadProvider('pinedrama', RS);

const LIVE = process.env.RUN_LIVE === '1';
const live = (name, fn) =>
  test(name, { skip: LIVE ? false : 'set RUN_LIVE=1 to run network test' }, fn);

// --- Offline ---------------------------------------------------------------
test('getInfo reports a movie provider', async () => {
  const info = JSON.parse(await callProvider('pinedrama', 'getInfo', []));
  assert.equal(info.type, 'movie');
  assert.equal(info.name, 'PineDrama');
  assert.ok(info.baseUrl);
});

test('getVideoSources needs a full episode url', async () => {
  const none = JSON.parse(await callProvider('pinedrama', 'getVideoSources', ['pd:abc']));
  assert.deepEqual(none, []);
});

// --- Live ------------------------------------------------------------------
live('getHome returns named rails', async () => {
  const sections = JSON.parse(await callProvider('pinedrama', 'getHome', [{}]));
  assert.ok(Array.isArray(sections) && sections.length >= 1, 'expected sections');
  assert.ok(
    sections.every((s) => typeof s.title === 'string' && Array.isArray(s.items)),
    'each section is {title, items[]}');
  assert.ok(
    sections.every((s) => s.items.every((m) => m.url.startsWith('pd:'))),
    'every item carries the pd: prefix');
});

live('search returns PineDrama results', async () => {
  const rows = JSON.parse(await callProvider('pinedrama', 'search', ['love', 1, {}]));
  assert.ok(Array.isArray(rows) && rows.length > 0, 'expected results');
  assert.ok(rows[0].id && rows[0].title && rows[0].url);
  assert.ok(rows[0].url.startsWith('pd:'), 'url carries the pd: prefix, got ' + rows[0].url);
});

live('sitemap fallback finds a catalogue-only title', async () => {
  const rows = JSON.parse(
    await callProvider('pinedrama', 'search', ['30 days till i marry', 1, {}]));
  assert.ok(rows.some((r) => r.url === 'pd:30-days-till-i-marry-my-husbands-nemesis'),
    'expected the sitemap slug in the results, got ' + JSON.stringify(rows.map((r) => r.url)));
});

live('show: search -> detail -> playable full episode', async (t) => {
  const rows = JSON.parse(await callProvider('pinedrama', 'search', ['love', 1, {}]));
  assert.ok(rows.length > 0, 'expected a search hit');
  let detail = null;
  let sources = [];
  for (const row of rows.slice(0, 6)) {
    const d = JSON.parse(await callProvider('pinedrama', 'getDetail', [row.url, {}]));
    if (!d || !Array.isArray(d.episodes) || !d.episodes.length) continue;
    const s = JSON.parse(
      await callProvider('pinedrama', 'getVideoSources', [d.episodes[0].url]));
    if (s.length) { detail = d; sources = s; break; }
  }
  assert.ok(detail, 'expected at least one playable title in the first 6 hits');
  assert.ok(detail.title && detail.title.length > 0, 'expected a title');
  assert.ok(sources[0].url, 'source has a url');
  assert.equal(sources[0].container, 'mp4');
  assert.equal(sources[0].headers.Referer, 'https://pinedrama.com/');
  const head = await fetch(sources[0].url, {
    method: 'GET',
    headers: { ...sources[0].headers, Range: 'bytes=0-1' },
  });
  assert.ok(head.status === 200 || head.status === 206,
    'expected 200/206 from the CDN, got ' + head.status);
  assert.match(String(head.headers.get('content-type') || ''), /video|octet-stream/);
});

live('getShorts returns a deduped drama feed', async () => {
  const list = JSON.parse(await callProvider('pinedrama', 'getShorts', [{}]));
  assert.ok(Array.isArray(list) && list.length > 0, 'expected a non-empty feed');
  assert.ok(list.every((m) => m.id && m.title && m.url && m.url.startsWith('pd:')),
    'every short is a playable pd: item');
  const ids = list.map((m) => m.id);
  assert.equal(new Set(ids).size, ids.length, 'no duplicates');
});
