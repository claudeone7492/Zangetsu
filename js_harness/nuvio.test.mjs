import { test } from 'node:test';
import assert from 'node:assert/strict';
import { loadProvider, callProvider } from './host.mjs';

loadProvider('nuvio', new URL('../providers/nuvio.js', import.meta.url));

const LIVE = process.env.RUN_LIVE === '1';
const live = (name, fn) =>
  test(name, { skip: LIVE ? false : 'set RUN_LIVE=1 to run network test' }, fn);

test('getInfo reports the Nuvio sports source', async () => {
  const info = JSON.parse(await callProvider('nuvio', 'getInfo', []));
  assert.equal(info.name, 'Nuvio Live Sports');
  assert.equal(info.type, 'movie');
  assert.ok(info.baseUrl);
});

live('getHome exposes live, upcoming, networks and replays', async () => {
  const sections = JSON.parse(await callProvider('nuvio', 'getHome', [{}]));
  const titles = sections.map((s) => s.title);
  for (const title of ['Live Now', 'Upcoming', '24/7 Channels', 'Replays']) {
    assert.ok(titles.includes(title), `missing ${title} section: ${titles}`);
  }
  assert.ok(sections.every((s) => s.items.length > 0));
});

live('getLive returns every sport, not just football', async () => {
  const items = JSON.parse(await callProvider('nuvio', 'getLive', [{}]));
  assert.ok(items.length > 0, 'expected live fixtures');
  const sports = new Set(items.map((x) => x.liveSport));
  assert.ok(sports.has('soccer'), 'expected football');
  assert.ok(sports.size > 2, `expected multiple sports, got ${[...sports]}`);
  assert.ok(items.every((x) => x.url.startsWith('nuviotv:')), 'expected handles');
  assert.ok(items.some((x) => x.liveInfo && x.liveInfo.length > 0), 'league info');
});

live('search finds a fixture by team name', async () => {
  const rows = JSON.parse(await callProvider('nuvio', 'search', ['arsenal', 1, {}]));
  assert.ok(rows.length > 0, 'expected matches');
  assert.ok(rows[0].url.startsWith('nuviotv:'));
});

live('a fixture resolves to a playable HLS stream with headers', async () => {
  const items = JSON.parse(await callProvider('nuvio', 'getLive', [{}]));
  const match = items.find((x) => x.liveBadge === 'LIVE') || items[0];
  const sources = JSON.parse(await callProvider('nuvio', 'getVideoSources', [match.url]));
  assert.ok(sources.length > 0, 'expected sources');
  assert.match(sources[0].url, /^https?:\/\//);
  assert.equal(sources[0].container, 'hls');
  assert.ok(sources[0].headers && sources[0].headers['User-Agent']);
});

live('a replay carries the CDN proxy referer, not the addon origin', async () => {
  const sources = JSON.parse(
    await callProvider('nuvio', 'getVideoSources', ['nuviotv:nuvio_sport_sf_5144']),
  );
  assert.ok(sources.length > 0, 'expected replay sources');
  const referers = sources.map((s) => (s.headers || {}).Referer || '');
  assert.ok(
    referers.some((r) => r && !/nuviosports\.xyz/i.test(r)),
    `expected a CDN referer, got ${referers}`,
  );
});

live('a 24/7 network player page decodes to an m3u8', async () => {
  const sources = JSON.parse(
    await callProvider('nuvio', 'getVideoSources', [
      'nuviotv:nuvio_sport_cdn_ch_xx_canal-9-dk',
    ]),
  );
  assert.ok(sources.length > 0, 'expected a decoded network stream');
  assert.match(sources[0].url, /\.m3u8(\?|$)/);
});
