// Runs a bundled provider against the live sites, outside the app.
//
// The bootstrap and the provider wrapper are read straight out of
// lib/core/provider/js_bootstrap.dart, so this exercises the real runtime —
// fetch, timers, htmlText/absUrl, the provider namespace — and only the native
// channel is faked. A provider that works here works in the app.
//
//   node tool/provider_probe.mjs moviebox "Pull Strings"
//   node tool/provider_probe.mjs moviebox "mb:<subjectId>|<slug>|2|1|1"
//
// Prints every resolved source with its subtitle tracks and downloads the
// first caption to prove the URL is fetchable without headers.

import { readFile } from 'node:fs/promises';
import { createHash, createDecipheriv } from 'node:crypto';
import { fileURLToPath } from 'node:url';
import vm from 'node:vm';
import path from 'node:path';

const root = path.dirname(path.dirname(fileURLToPath(import.meta.url)));
const bootstrapDart = await readFile(
  path.join(root, 'lib/core/provider/js_bootstrap.dart'),
  'utf8',
);

function dartRawString(name) {
  const marker = `const String ${name} = r'''`;
  const start = bootstrapDart.indexOf(marker);
  if (start === -1) throw new Error(`no raw string ${name} in js_bootstrap.dart`);
  const from = start + marker.length;
  return bootstrapDart.slice(from, bootstrapDart.indexOf("'''", from));
}

function providerWrapperTemplate() {
  const start = bootstrapDart.indexOf('String wrapProviderSource');
  if (start === -1) throw new Error('no wrapProviderSource in js_bootstrap.dart');
  const from = bootstrapDart.indexOf("'''", start) + 3;
  return bootstrapDart.slice(from, bootstrapDart.indexOf("'''", from));
}

const debug = Boolean(process.env.PROBE_DEBUG);

function cryptoChannel(msg) {
  if (msg.op === 'sha256') {
    return createHash('sha256').update(String(msg.message), 'utf8').digest('hex');
  }
  if (msg.op === 'aesCtrDecrypt') {
    const decipher = createDecipheriv(
      'aes-128-ctr',
      Buffer.from(msg.keyHex, 'hex'),
      Buffer.from(msg.counterHex, 'hex'),
    );
    const data = Buffer.from(msg.dataB64, 'base64');
    return Buffer.concat([decipher.update(data), decipher.final()]).toString('base64');
  }
  throw new Error(`unsupported crypto op ${msg.op}`);
}

const context = vm.createContext({
  console,
  setTimeout,
  clearTimeout,
  setInterval,
  clearInterval,
  Promise,
  URL,
  URLSearchParams,
  TextDecoder,
  TextEncoder,
  Buffer,
  AbortSignal,
  atob: (s) => Buffer.from(s, 'base64').toString('binary'),
  btoa: (s) => Buffer.from(s, 'binary').toString('base64'),
  fetch: (url, opts) => globalThis.fetch(url, opts),
});

function sendMessage(channel, json) {
  const msg = JSON.parse(json);
  switch (channel) {
    case 'fetch':
      if (debug) console.error(`→ ${msg.method} ${msg.url.slice(0, 100)}`);
      globalThis
        .fetch(msg.url, {
          method: msg.method,
          headers: msg.headers,
          body: msg.body ?? undefined,
          redirect: msg.followRedirects === false ? 'manual' : 'follow',
          signal: msg.timeoutMs ? AbortSignal.timeout(msg.timeoutMs) : undefined,
        })
        .then(async (res) => {
          const headers = {};
          for (const [k, v] of res.headers) headers[k.toLowerCase()] = v;
          const body = await res.text();
          if (debug) console.error(`  ← ${res.status} ${body.length}b ${msg.url.slice(0, 90)}`);
          context.__resolveFetch(
            msg.id,
            JSON.stringify({
              status: res.status,
              statusText: res.statusText,
              headers,
              body,
              url: res.url,
            }),
          );
        })
        .catch((e) => {
          if (debug) console.error(`  ✗ ${msg.url.slice(0, 90)}: ${e.message}`);
          context.__rejectFetch(msg.id, String(e.message || e));
        });
      return;
    case 'timer':
      setTimeout(() => context.__fireTimer(msg.id), msg.ms || 0);
      return;
    case 'crypto':
      try {
        context.__resolveCrypto(msg.id, cryptoChannel(msg));
      } catch (e) {
        context.__rejectCrypto(msg.id, String(e.message || e));
      }
      return;
    case 'console':
      if (debug) console.error(`[${msg.level}]`, ...(msg.args || []));
      return;
    default:
      throw new Error(`unknown channel ${channel}`);
  }
}

context.sendMessage = sendMessage;
vm.runInContext(dartRawString('kJsBootstrap'), context, { filename: 'js_bootstrap.js' });

function loadProvider(sourceId, js) {
  const wrapped = providerWrapperTemplate()
    .replaceAll('$src', sourceId)
    .replace('$providerJs', js);
  vm.runInContext(wrapped, context, { filename: `${sourceId}.js` });
  const provider = context.__providers[sourceId];
  if (!provider) throw new Error(`provider ${sourceId} did not register`);
  return provider;
}

function settle(promise, ms = 90000) {
  let timer;
  const timeout = new Promise((_, reject) => {
    timer = setTimeout(() => reject(new Error('timed out')), ms);
  });
  return Promise.race([promise, timeout]).finally(() => clearTimeout(timer));
}

async function main() {
  const [source = 'moviebox', query = 'Pull Strings'] = process.argv.slice(2);
  const js = await readFile(path.join(root, 'assets/providers', `${source}.js`), 'utf8');
  const provider = loadProvider(source, js);

  let episodeUrl = query;
  if (!query.startsWith('mb:')) {
    const hits = (await settle(provider.search(query, 1))) || [];
    const show =
      hits.find((h) => (h.title || '').toLowerCase() === query.toLowerCase()) || hits[0];
    if (!show) throw new Error(`no search hit for ${query}`);
    console.log(`show: ${show.title} — ${show.url}`);
    const seasons = show.seasons && show.seasons.length ? show.seasons : [1];
    episodeUrl = `${show.url}|${seasons[0]}|1`;
  }
  console.log(`episode: ${episodeUrl}\n`);

  const sources = (await settle(provider.getVideoSources(episodeUrl))) || [];
  if (!sources.length) throw new Error('provider returned no sources');
  if (process.env.PROBE_JSON) {
    console.log(JSON.stringify(sources, null, 2));
    return;
  }

  for (const s of sources) {
    const subs = s.subtitles || [];
    console.log(`${s.quality || '?'} ${s.container || ''} — ${subs.length} subtitle(s)`);
    for (const sub of subs) {
      console.log(
        `   ${(sub.lang || '??').padEnd(6)} ${(sub.label || '').padEnd(16)} ${sub.url.slice(0, 68)}`,
      );
    }
  }

  const first = sources.flatMap((s) => s.subtitles || [])[0];
  if (!first) {
    console.log('\nno subtitles on any source');
    return;
  }
  const res = await globalThis.fetch(first.url);
  const body = await res.text();
  console.log(
    `\ncaption fetch: http=${res.status} bytes=${body.length} cues=${(body.match(/-->/g) || []).length}`,
  );
  console.log(body.split('\n').slice(0, 3).join('\n'));
}

main().catch((e) => {
  console.error('probe failed:', e.message);
  process.exit(1);
});
