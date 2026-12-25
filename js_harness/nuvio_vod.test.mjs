import { test } from 'node:test';
import assert from 'node:assert/strict';
import { loadProvider, callProvider } from './host.mjs';

const NV = new URL('../providers/nuvio_vod.js', import.meta.url);
loadProvider('nuvio_vod', NV);

const LIVE = process.env.RUN_LIVE === '1';
const live = (name, fn) =>
  test(name, { skip: LIVE ? false : 'set RUN_LIVE=1 to run network test' }, fn);

// --- Offline ---------------------------------------------------------------
test('getInfo reports a movie provider', async () => {
  const info = JSON.parse(await callProvider('nuvio_vod', 'getInfo', []));
  assert.equal(info.type, 'movie');
  assert.equal(info.name, 'Nuvio Streams');
});

test('a handle that is not nv: resolves to no sources', async () => {
  for (const bad of ['', 'mb:123|slug|1|1|1', 'nv:', 'nv:|||']) {
    const out = JSON.parse(await callProvider('nuvio_vod', 'getVideoSources', [bad]));
    assert.deepEqual(out, [], `expected [] for ${JSON.stringify(bad)}`);
  }
});

// --- Live ------------------------------------------------------------------
live('getHome lists TMDB rails of nv: items', async () => {
  const sections = JSON.parse(await callProvider('nuvio_vod', 'getHome', [{}]));
  assert.ok(Array.isArray(sections) && sections.length >= 2, 'expected rails');
  for (const sec of sections) {
    assert.ok(sec.title && sec.items.length, 'rail has a title and items');
    for (const it of sec.items) {
      assert.ok(it.id && it.title && it.url, 'items are MediaItem-shaped');
      assert.ok(it.url.startsWith('nv:'), 'url carries the nv: prefix, got ' + it.url);
    }
  }
});

live('search maps TMDB hits, skipping people', async () => {
  const rows = JSON.parse(await callProvider('nuvio_vod', 'search', ['fight club', 1, {}]));
  assert.ok(rows.length > 0, 'expected hits');
  for (const r of rows) {
    assert.ok(r.url.startsWith('nv:'), 'nv: handle, got ' + r.url);
    assert.ok(!r.url.includes('person'), 'people are not playable titles');
  }
});

live('a tv handle exposes seasons of real episodes', async () => {
  const detail = JSON.parse(await callProvider('nuvio_vod', 'getDetail', ['nv:1399|tv', {}]));
  assert.equal(detail.type, 'tv');
  assert.ok(detail.title, 'expected a title');
  assert.ok(detail.episodes.length > 10, 'expected a full episode list');
  const ep = detail.episodes[0];
  assert.match(ep.url, /^nv:1399\|tv\|\d+\|\d+$/, 'episode url carries season and episode');
});

live('a movie resolves through the Nuvio plugins', async () => {
  const sources = JSON.parse(
    await callProvider('nuvio_vod', 'getVideoSources', ['nv:550|movie|0|0']));
  assert.ok(sources.length >= 1, 'expected at least one source');
  for (const s of sources) {
    assert.match(s.url, /^https?:\/\//, 'source is a direct url');
    assert.ok(['hls', 'mp4', 'dash'].includes(s.container), 'known container');
    // Every mapped source is attributed to the plugin that answered, so a
    // regression in the merge shows up as a bare label.
    assert.match(s.label, /^(VidRock|VidNest|VidLink|VixSrc) · /, 'label names its plugin');
    assert.ok(s.subtitles.length <= 15, 'subtitle list stays pickable');
  }
});
