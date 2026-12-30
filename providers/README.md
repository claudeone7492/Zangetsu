# Bundled provider pack

Each `*.js` here is a source the app ships and can run. `assets/providers/`
holds symlinks to these files plus `manifest.json`, the pack index; editing a
provider here is immediately visible to the bundled pack.

Every source in the pack was verified end-to-end before it was added —
browse (`getHome`) → search → detail → reader/playback — with a live probe
(`RUN_LIVE=1 node js_harness/verify_pack.mjs`) and a per-source `node:test`
under `js_harness/`. A source that does not resolve fully is not added.

## Live / streaming sources

| id | site | kind | notes |
|---|---|---|---|
| `iptv` | iptv-org | live TV | per-category M3U playlists (JsDelivr / GitHub Pages mirrors) |
| `moviebox` | themoviebox.xyz | movie / shorts / live sports | `getLive` reads the `live:` match list; `getShorts` the short-drama subjects. `/subject/play` sits behind three header gates — `x-fetc-url: h5sec\u00A0`, `x-fetch-thief: everyday\u00A0` and, on play only, `x-fetch-thief1: everyday1\u00A0` (every value ends in a non-breaking space); drop any one of them and the edge still answers 200, but with one 23-second 824 KB MP4 for every title. Sub-minute entries are filtered out of the source list, so the stub is never offered for playback |
| `nollywood` | themoviebox.xyz | African movies / series | Nollywood/Yoruba/Naija/Nigerian/African rails and paged search; free full episodes via the MovieBox play API, with the same three header gates and the same stub filter |
| `nuvio_vod` | themoviedb.org + Nuvio plugins | movies / series (global, up to 2160p) | TMDB catalogue, playback from the Nuvio plugin pack (VidRock / VidNest / VidLink / VixSrc) via a CommonJS host; see below |
| `pinedrama` | pinedrama.com | TikTok short dramas / AI dramas | genre rails + keyword search; every episode resolves to a full signed MP4 via `/api/episode/getEpisodePlayUrl` |
| `ziztv` | ziztv.com | African AI dramas | public `/api/*` catalogue, 32 titles; free episodes resolve to Cloudflare Stream signed HLS, locked episodes are filtered out |
| `streamfree` | streamfree.top | live sports | public JSON API + JW-Player embeds that mint signed HLS on `cdn1.strmfree.st` |

`nollywood` reuses the MovieBox API but keeps the catalogue African: the home
rails come from the Nollywood shelf plus Nollywood/Yoruba/Naija/Nigerian/African
searches, and search biases the same way. Episodes resolve through the free
`subject/play` endpoint; MovieBox's CDN is region-sensitive, so a 426/428 from
the edge means the request came from outside a supported region, not that the
provider failed to resolve.

`pinedrama` is the cross-check of TikTok's overseas PineDrama line. The public
site exposes the full episode list in its series page and one unauthenticated
playback route, `/api/episode/getEpisodePlayUrl`, which returns a signed
`v.pinedrama.com` MP4 for the requested episode. The CDN answers 500 unless the
request carries `Referer: https://pinedrama.com/`; the provider sends it on the
source. The root page is a marketing landing page for some HTTP clients, so the
home rail reads the `/genres/all` and `/genres/romance` poster grids instead.
Search first uses the site's `/search?keyword=` page; when that page only
returns its generic six suggestions, the provider falls back to the movie
sitemap (`sitemap/movie.xml`, ~6.3k drama slugs). Verified live: a 14-episode
show resolved episode 1 to a 12.5 MB, 206-range MP4, and a sitemap-only title
resolved through search → detail → playback.

`ziztv` is the ZiZ TV African AI drama app and web front. Its Flutter app calls
the same public `/api/*` endpoints the web page uses: `/api/home`,
`/api/dramas`, `/api/search-dramas`, `/api/fetch-drama-by-id`, and
`/api/category`. The actual video host is Cloudflare Stream (customer
`qebtsr4791enbpp6`): free episodes carry a signed `video_file_url` HLS
manifest, while locked episodes carry `video_file_url: null` and a
`coins_to_unlock` price. The provider lists only the free episodes and
re-fetches the drama when resolving a stream because the tokens expire in about
two hours. Verified live 2026-12-03: 32 titles, 251 episodes, 92 free / 159
locked; a free episode resolved to a Cloudflare Stream HLS manifest.

`streamfree` covers soccer, basketball, hockey, combat, baseball, American
football, motorsport, tennis and cricket. Its fixtures are 24/7 channels and
matches; each resolves through `/get-stream-key/<key>` (which names the CDN
path) and the embed page's own token. Verified live 2026-11-13: a 24/7 channel
resolved to a real `#EXTM3U` playlist, and a match in play resolved while the
same URL 404s once the match ends — the fixture, not a VOD, is the stream.

## Novel / manga sources

| id | site | kind | reader |
|---|---|---|---|
| `wattpad` | wattpad.com | novel | text |
| `freewebnovel` | freewebnovel.com | novel | text |
| `novelbin` | novelbin.xyz | novel | text (JSON API) |
| `novelbuddy` | novelbuddy.me | novel | text |
| `novelfull` | novelfull.com | novel | text |
| `fanmtl` | fanmtl.com | novel | text |
| `novelcool` | novelcool.com | novel | text |
| `novelping` | novelping.com | novel | text |
| `novelrare` | novelrare.com | novel | text |
| `wondernovels` | wondernovels.com | novel | text |
| `wuxiaworld` | wuxiaworld.site | novel | text |
| `tapas` | tapas.io | novel | text |
| `gutenberg` | gutenberg.org | novel | text |
| `inkitt` | inkitt.com | novel | text (JSON API) — search, detail and reading; its homepage endpoints are gone, so the source contributes no Home rail |
| `novelfire` | novelphoenix.com | novel | text |
| `novelhi` | novelhi.com | novel | text (JSON API); book pages sit under a genre segment the search API does not return, so the slug is resolved from the homepage's genre list before opening |
| `novelight` | novelight.net | novel | text |
| `readnovelfull` | readnovelfull.com | novel | text |
| `mangakakalot` | mangakakalot.fun | manga | page images |
| `mangakatana` | mangakatana.com | manga | page images |
| `mangapill` | mangapill.com | manga | page images |
| `mangadex` | mangadex.org | manga | page images |
| `mangaread` | mangaread.org | manga | page images |
| `mangadna` | mangadna.com | manga | page images |
| `mangafreak` | ww3.mangafreak.me | manga | page images |
| `mangahub` | mangahub.io | manga | page images |
| `mangakakalotgg` | mangakakalot.gg | manga | page images |
| `manganato` | manganato.gg | manga | page images |
| `weebcentral` | weebcentral.com | manga | page images |
| `mangabats` | mangabats.com | manga | page images |
| `asurascans` | asurascans.com | manga | page images |
| `tapas-comics` | tapas.io | manga | page images |
| `mangafox` | mangafox.la | manga | page images |
| `mangahere` | mangahere.cc | manga | page images |
| `mangapanda` | mangapanda.onl | manga | page images |

`tapas` and `tapas-comics` are one file (`providers/tapas.js`) registered twice:
the provider reads its own runtime id (`__SOURCE_ID`) and serves novels or
comics accordingly. A novel chapter is HTML text; a comic chapter is a list of
page images.

The manga pack also carries `mangadex`, `mangaread`, `mangadna`, `mangafreak`,
`mangahub`, `mangakakalotgg`, `manganato`, `weebcentral`, `mangabats` and
`asurascans`. Each was walked live from browse to chapter images; the per-source
tests under `js_harness/` cover the same path (`getHome` → `search` →
`getDetail` → `getPages`).

## Maintained extension catalogues

Providers whose sites changed their markup are no longer bundled as hand-written
JS. On first launch the app seeds the actively maintained catalogues and installs
their English entries, so those sources keep resolving without a port:

| catalogue | ecosystem | installed automatically |
|---|---|---|
| `lnreader/lnreader-plugins` (`plugins/v3.0.0`) | LNReader novels (JS) | every English plugin |
| `keiyoushi/extensions` | Mihon manga (native APK, Android) | MangaPanda, MangaFox, MangaHere and their `.onl`/`.fun` variants |
| `m2k3a/mangayomi-extensions` + `kegareta-sauces` | Mangayomi manga/novel (Dart/JS) | every English manga/novel source |
| `phisher98/cloudstream-extensions-phisher`, `recloudstream/extensions` | CloudStream extensions (native, Android) | the repo catalog — plugins install one by one from the CloudStream tab |

### Nuvio plugins

Nuvio ships no hand-written movie/TV scrapers either: playback comes from
*plugins*, one CommonJS file each exporting
`getStreams(tmdbId, mediaType, season, episode, settings)`. `nuvio_vod` is the
host for that contract, so a Nuvio plugin runs without a port:

* the catalogue (rails, search, detail, episode list) comes from TMDB with the
  key the app already embeds;
* playback asks every plugin in `PLUGINS` — currently
  `streamcraftlabs/nuvio-plugin` (VidRock, VidNest, VidLink, VixSrc) — and
  merges the answers into ordinary `VideoSource`s, tagged with the plugin that
  produced them;
* plugin code is fetched once, cached for the session and evaluated inside the
  JS runtime through a function-scope CommonJS shim (`module` / `exports` /
  `require`-throws), so nothing is bundled that the pack does not own;
* a plugin whose upstream is Cloudflare-gated returns `[]` instead of throwing,
  and one dead scraper never empties the list.

Adding a plugin is one entry in `PLUGINS`. Verified live with
`RUN_LIVE=1 node --test js_harness/nuvio_vod.test.mjs`: Fight Club (TMDB 550)
resolves 7 sources up to 2160p HLS with subtitles, and the top VidRock 1080p
playlist answers `#EXTM3U`.

The repositories also appear in the Sources screens, so any remaining language
or source can be installed from the catalogue. Install markers live in
`lnreader_defaults`, `mihon_defaults` and `mangayomi_defaults`; a partial
failure leaves its marker unset and retries only the missing entries next boot.

`novelbin` reads the `novelbin.xyz` front end's static JSON API
(`boxnovela.b-cdn.net`): `lists/popular.json` for the home rail,
`lists/search.json` for title search, `novel/<slug>.json` for metadata,
`chapters/<id>.json` for the full chapter list, and
`read/<id>/<index>.json` for chapter HTML. The old `novelbin.cc` HTML chapter
route answered 429 after a detail walk; the JSON route has the same catalogue
without that rate limit.

## Intentionally excluded (WAF / JS-shield blocked)

These reading sites were probed and cannot be served without a real browser
executing a bot challenge. Each returns a challenge shell — or a flat block —
to a plain fetch, so a provider could not read them:

| site | response | why |
|---|---|---|
| quotev.com | 200, 46-byte body | custom JS/AES shield that sets a cookie; needs script execution |
| royalroad.com | 403 | WAF block on non-browser clients |
| archiveofourown.org | 418 | anti-bot ("I'm a teapot") block |
| scribblehub.com | 403 | Cloudflare block |

They are left out on purpose: shipping a source that cannot fetch would only
surface an error to the reader. If a site later becomes reachable, it can be
added the same way as the sources above.
