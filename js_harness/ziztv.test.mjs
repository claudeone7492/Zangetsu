import { test } from 'node:test';
import assert from 'node:assert/strict';
import { loadProvider, callProvider } from './host.mjs';

const RS = new URL('../providers/ziztv.js', import.meta.url);
loadProvider('ziztv', RS);

const LIVE = process.env.RUN_LIVE === '1';
const live = (name, fn) =>
  test(name, { skip: LIVE ? false : 'set RUN_LIVE=1 to run network test' }, fn);

// --- Offline ---------------------------------------------------------------
test('getInfo reports a movie provider', async () => {
  const info = JSON.parse(await callProvider('ziztv', 'getInfo', []));
  assert.equal(info.type, 'movie');
  assert.equal(info.name, 'ZiZ TV');
  assert.ok(info.baseUrl);
});

test('getVideoSources needs a full episode url', async () => {
  const none = JSON.parse(await callProvider('ziztv', 'getVideoSources', ['ziz:88']));
  assert.deepEqual(none, []);
});

// --- Live ------------------------------------------------------------------
live('getHome returns named rails', async () => {
  const sections = JSON.parse(await callProvider('ziztv', 'getHome', [{}]));
  assert.ok(Array.isArray(sections) && sections.length >= 3, 'expected sections');
  assert.ok(
    sections.every((s) => typeof s.title === 'string' && Array.isArray(s.items)),
    'each section is {title, items[]}');
  assert.ok(
    sections.every((s) => s.items.every((m) => m.url.startsWith('ziz:'))),
    'every item carries the ziz: prefix');
});

live('search returns ZiZ TV results', async () => {
  const rows = JSON.parse(await callProvider('ziztv', 'search', ['love', 1, {}]));
  assert.ok(Array.isArray(rows) && rows.length > 0, 'expected results');
  assert.ok(rows[0].id && rows[0].title && rows[0].url);
  assert.ok(rows[0].url.startsWith('ziz:'), 'url carries the ziz: prefix, got ' + rows[0].url);
});

live('detail exposes free episodes and genres', async () => {
  const d = JSON.parse(await callProvider('ziztv', 'getDetail', ['ziz:88', {}]));
  assert.equal(d.title, 'WHEN TIME SPOKE');
  assert.ok(d.episodes.length >= 1, 'expected at least one free episode');
  assert.ok(d.episodes.every((e) => e.url.startsWith('ziz:88|')));
  assert.ok(d.genres.includes('Nigeria'), 'expected country genre, got ' + JSON.stringify(d.genres));
});

live('free episode resolves to a Cloudflare Stream HLS manifest', async () => {
  const d = JSON.parse(await callProvider('ziztv', 'getDetail', ['ziz:88', {}]));
  const sources = JSON.parse(
    await callProvider('ziztv', 'getVideoSources', [d.episodes[0].url]));
  assert.ok(sources.length > 0, 'expected a source');
  assert.equal(sources[0].container, 'hls');
  assert.match(sources[0].url, /cloudflarestream\.com\/.+\/manifest\/video\.m3u8/);
  const r = await fetch(sources[0].url, { headers: sources[0].headers });
  assert.equal(r.status, 200);
  assert.match(String(r.headers.get('content-type') || ''), /mpegurl/);
  assert.match(await r.text(), /^#EXTM3U/);
});

live('getShorts returns the full deduped catalogue', async () => {
  const list = JSON.parse(await callProvider('ziztv', 'getShorts', [{}]));
  assert.ok(Array.isArray(list) && list.length >= 30, 'expected the catalogue');
  assert.ok(list.every((m) => m.id && m.title && m.url.startsWith('ziz:')));
  const ids = list.map((m) => m.id);
  assert.equal(new Set(ids).size, ids.length, 'no duplicates');
});
