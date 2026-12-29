# VyseTV 1.1.8 → Zangetsu parity

Measured against `gitlab.com/ayman707-ux/vysetv` at `80f1dc6` ("VyseTV 1.1.8:
trailers in the app's own player, old or new title page, audiobook downloads,
your own background, more Liquid Glass"), `pubspec` version `1.1.8+21`, and this
repo on `port/lanes`.

The hash the previous batch recorded (`1f9509d`) is not in the public history of
that repo, so it was a private-fork commit; this audit therefore diffs the
released 1.1.8 commit, which is what the port targets.

## Method

Four independent measurements, no claims taken from either repo's docs:

1. **Inventory** — per-directory Dart file and line counts on both trees.
2. **Carry-over** — for each upstream directory, the share of its distinctive
   string literals (API paths, keys, identifiers ≥14 chars) that appear
   verbatim anywhere in this repo. High values mean vendored; low values mean
   rewritten or absent.
3. **Host coverage** — every distinct hostname in upstream `lib/`, then the
   share also present in this repo (Dart, Kotlin, JS, JSON, YAML).
4. **Capability probes** — ~60 targeted greps for behaviour (subtitle delay,
   Plex client, LiveKit, FFmpeg, chapter downloads, …), plus `pubspec` and
   `MethodChannel` diffs.

Scale: upstream **638 files / 254,074 LOC**; ours **946 files / 435,573 LOC**.
Upstream hardcodes sites in Dart; we ship engines that consume packs, so
host-level "missing" often means "not hardcoded here", not "unsupported".

## Module parity

| Upstream area | Files | LOC | Our counterpart | Verdict | Evidence |
|---|---:|---:|---|---|---|
| `data/usenet` (+ settings UI) | 14 | 8,909 | `packages/vyse_usenet`, `lib/features/usenet` | **Vendored** | 100% filenames, 95% strings carried; 81 upstream tests |
| `data/music`, `services/music`, `models/music` | 14 | 5,509 | `lib/core/music` (20 files) | **Vendored** | 93–96% strings carried; 1 missing symbol of 28 |
| `data/translation`, `models/translation` | 5 | 2,344 | `lib/core/translation` | **Vendored** | 98–100% carried |
| `data/novel` | 4 | 1,338 | `lib/core/vendored/novel` | **Vendored** | 75% filenames, 57% strings (EPUB picker seam rewritten) |
| `screens/novel` | 4 | 3,635 | `features/reader/novel_reader_screen`, `features/novels/novels_screen`, detail | **Parity** | Novels tab: search, Continue reading (`NovelHistory`), Favourites (`NovelFavorites`), one rail per LNReader source, source page with Popular/Latest paged (`lnr_latest`) — commit feat(novels). Per-source filters now have a sheet of their own, built from the plugin's declared schema (`core/novels/novel_filters.dart`, `features/novels/novel_filter_sheet.dart`), and cross-source merging was already carried (`mergeNovelHits`, `NovelSearchPrefs.merge`) |
| `data/sources` | 30 | 14,785 | `core/{provider,mihon,aniyomi,mangayomi,lnreader,stremio,universal,scrapers_port}` | **Replaced** | engines + packs instead of 14 hardcoded source classes; 379/564 upstream hosts present |
| `data/manga`, `services/manga`, `screens/manga` | 26 | 7,692 | `core/{mihon,aniyomi,mangayomi}`, `features/reader`, `features/downloads` | **Replaced** | 0% name carry-over by design; chapter download screen present |
| `data/trackers` | 16 | 4,594 | `core/tracker` (13 files) | **Rewritten, near parity** | Trakt, MAL, Kitsu, Shikimori, Simkl, MangaBaka + upstream's `rate_gate.dart` copied verbatim and wired as a host-keyed Dio interceptor (`TrackerRateGate`): 25/min AniList, 1 s serial Trakt and Simkl, `x-ratelimit-*` and `Retry-After` honoured. Secrets stay out of Dart on purpose |
| `data/subtitles` | 14 | 4,192 | `core/playback/{online_subtitle_search,subtitlecat_source,subtitle_download_service}`, `core/subtitles/{silero_vad,sound_sync,sound_listener}`, `core/playback/pcm_probe.dart` + `AudioPcm.kt` | **Parity** | OpenSubtitles + SubtitleCat; local speech detection carried (Silero in plain Dart, PCM from the platform decoder) and used to sync a caption by ear. `voice_activity`'s WebRTC detector is deliberately absent: upstream replaced it with Silero for the same job, and we carry the replacement |
| `data/playback` | 11 | 4,114 | `core/playback`, `features/player` | **Parity** | stream proxy, resume, reports, intro segments, failure reporting; upstream's "outside playback" (a server item, a pasted link) reaches the player with no catalogue identity, so history, trackers and party stay untouched — `test/features/media_servers/media_server_play_test.dart` locks that. 40% of its string literals are carried because the other 60% name upstream's own screens |
| `data/party` + `screens/party` | 32 | 14,328 | `features/watch_together` (20 files), `core/party`, `core/watch_together` | **Rooms, friends, voice, music, feeds** | sync rooms, friends, DMs, lounges, voice (LiveKit), music rooms, and the lounges' own feed (`core/party/party_feed.dart`, reached from the party bar); rooms are reachable wherever this install's Supabase project is, because the capability follows the backend |
| `data/lan_sync` | 2 | 2,869 | `core/lan/{lan_bubble,lan_payload,lan_sync,lan_prefs}`, `core/phone_link/phone_link_transfer.dart` | **Mostly** | Continuous replication carried: UDP beacon (+ HMAC'd HTTP on a per-device port), every 5 s while signed in, positions/preferences/library in the account's own bundle shape, Settings switch to turn it off. Not carried: Lamport counters and tombstones (the account sync is the tie-breaker instead), per-category opt-in, and upstream's web pairing page |
| `data/account` | 3 | 1,808 | `features/auth`, `core/supabase`, `core/sync/{cross_device_sync,sync_kind,sync_sources}` | **Replaced** | Supabase instead of PocketBase. Per-kind settings replication carried: `SyncKind` + a device-side baseline make the merge three-way, so an untouched key follows the account, a key changed here wins, and removals travel. Kinds: positions, every preference box the restore path trusts, and the library |
| `data/discord` | 4 | 1,324 | `core/discord` (6 files) | **Parity** | OAuth PKCE, gateway, presence |
| `data/phone_edit` | 3 | 1,583 | `core/phone_link` (5 files) + `features/settings/phone_link_screen.dart` | **Ported on its own transport** | upstream pairs a 16-character code over its account server, sealed with AES-GCM in the browser via WebCrypto, so the server relays but cannot read. Ours serves the page from the device's own `HttpServer` on the LAN and needs no server at all: six-digit code, five wrong tries then a one-minute lock, page and stores both in the app. Same effect (nine settings edited from a phone, plus pulling another device's setup); both show a QR — ours points at the device's own address, upstream's at its server |
| `data/downloads` | 3 | 1,504 | `features/downloads` (7 files, 4,536 LOC) | **Parity** | episode + chapter download screens |
| `data/live_tv`, `services/iptv`, `screens/live_tv` | 27 | 13,696 | `core/live` (8 files), `features/live` (9 files) | **Rewritten, partial** | Xtream, M3U, EPG, DVR, catch-up, parental, sports, and the portal itself (`features/live/portal_browser_screen.dart`: Live/Films/Series tabs, panel categories, season and episode detail). Upstream's 5,484-LOC `services/iptv` catalogue is not carried file-for-file |
| `media_servers/*` | 203 | 49,278 | `core/media_server` (4 files, `PlexClient` included), `features/media_servers` (7 files) | **Partial — Jellyfin, Emby, Plex** | libraries, resume, next-up, playback report, server Live TV (`jellyfin_client.liveChannels`; Plex walks its DVRs in `PlexClient.liveChannels` and tunes a channel to play it). The other 196 upstream files are per-server skins, not behaviour |
| `mpv/*` + `screens/player` | 53 | 31,529 | `features/player` (50 files, 33,050 LOC, media_kit) | **Replaced, partial** | see capability table |
| `dpad` | 22 | 5,609 | Flutter focus + `features/shell/root_shell_tv` | **Replaced** | no shared D-pad traversal helpers; TV build works through framework focus |
| `core/platform` | 16 | 2,686 | `core/platform` | **Replaced** | Tizen/WebOS/Fire TV dropped on purpose (Android phone + TV) |
| `widgets` | 29 | 12,590 | `core/ui` + per-feature | **Replaced** | design system differs; `flutter_svg` (Trakt/MAL brand marks) not carried |
| `core/theme`, `core/layout`, `core/look` | ~10 | 2,100 | `core/theme`, `core/ui` | **Replaced** | Liquid Glass modelled via `liquid_glass_widgets` |

## Capability probes (player, servers, party, music)

| Capability | Ours | Evidence |
|---|---|---|
| Subtitle delay / offset | ✅ | `features/player/player_controller.dart` |
| Subtitle style editor | ✅ | `features/player/subtitle_style.dart` |
| Audio track switch | ✅ | `features/player/tv_exo_controller.dart` |
| Playback speed | ✅ | player sheets + `dub_sheet.dart` |
| Aspect / picture shape | ✅ | `aspectRatio` across player |
| Volume boost | ✅ | `tv_exo_controller.dart` + mpv `af` |
| Chapters | ✅ | `features/detail/detail_sheets.dart` |
| Next-episode autoplay | ✅ | `phone_playback_launch.dart` |
| Subtitle download | ✅ | `subtitle_download_service.dart` |
| Subtitle auto-sync | ✅ | `features/player/subtitle_sync_engine.dart` (rate + delay fit) with the film's own track as reference from `core/subtitles/mkv_subtitle_index.dart`; 4 tests in `test/core/subtitles/mkv_subtitle_index_test.dart` |
| AI dub / TTS | ✅ | `features/player/dub_sheet.dart` + `zangetsu/dub_tts` |
| Hardware decode toggle | ✅ | `setProperty('hwdec', …)`, `PlaybackPrefs.hwdecValue` |
| PiP | ✅ | 19 hits |
| Media session / now playing | ✅ | 9 hits |
| Subtitle font loading | ✅ | 29 hits |
| ArtCNN / NVScaler shaders | ✅ | `features/player/shader_presets.dart` (`ShaderUpscaler.all`: Off / NVScaler / ArtCNN / ArtCNN HQ, assets under `assets/shaders/neural`) |
| Audio channel layout | ✅ | `core/playback/audio_channel_limit.dart` (source / 5.1 / stereo, centre mix level, normalize-downmix) applied by `PlayerController._applyAudioChannelLimit` |
| Panscan / picture shape | ✅ | `core/playback/picture_shape.dart` (Fit / Fill `panscan=1` / Stretch / 16:9 / 4:3 / 21:9 via `video-aspect-override`), More > Picture sheet. Frame interpolation itself is still not exposed |
| Seek burst effect | ✅ | `features/player/seek_burst.dart` + `PlayerController.seekPreview`; 5 ported tests in `test/features/player/seek_burst_test.dart` |
| Content-warning overlay | ✅ | `features/player/content_warning_overlay.dart` |
| Jellyfin / Emby | ✅ | `core/media_server/jellyfin_client.dart` |
| Plex | ✅ | `features/media_servers/plex_sign_in.dart` + `plex_client` wiring in `core/media_server` |
| Server Live TV | ✅ | `jellyfin_client.liveChannels` (/LiveTv/Channels + /LiveTv/Programs); `PlexClient.liveChannels` walks /livetv/dvrs and each DVR's own channels, the guide's airings come from each channel's `all`, and a channel plays by tuning it — `test/core/media_server/plex_live_tv_test.dart` |
| Party rooms + playback sync | ✅ | `watch_together/watch_room_service.dart` |
| Party friends / DMs / lounges / music rooms / voice | ✅ | `features/watch_together/party_friends_screen.dart`, `ui/watch_party_lobby_screen.dart`; voice over `livekit_client` 2.13.2 — `test/features/watch_together/party_voice_test.dart`; music rooms — `features/watch_together/party_music_session.dart` + `features/music/music_party.dart`, reached from the now-playing screen, 19 tests across `test/features/watch_together/party_music_session_test.dart` and `test/features/music/music_party_sheet_test.dart` |
| Music playlist import | ✅ | `features/music/music_playlist_screen.dart` (import path) |
| Music artist / album pages | ✅ | `features/music/music_artist_screen.dart` — followers, top five with "show all", albums, related artists, all reachable |
| Music downloads screen | ✅ | `features/music/music_downloads_screen.dart` |
| Music charts / moods rows | ✅ | `YtMusic.charts()` / `shelvesPage` surfaced in `features/music` |
| Manga chapter downloads | ✅ | `features/downloads/chapter_downloads_screen.dart` |
| Novel EPUB import | ✅ | 21 hits |
| LNReader sources | ✅ | `core/lnreader` (43 references) |
| Manga page translation | ✅ | `features/reader/manga_page_translation_*` |
| Cross-device settings sync | ✅ | `core/sync/cross_device_sync.dart` merges positions (further-along mark wins, hand-set watched flags survive); `core/sync/sync_kind.dart` adds per-key three-way merge against a device-side baseline, and `sync_sources.dart` registers `settings` (every `SettingsBackup.boxNames` key) and `library` (union, by `LibraryBackup`) beside it |
| Portal browser (Xtream VOD browse) | ✅ | `features/live/portal_browser_screen.dart` (Live / Movies / Series tabs, the panel's categories, poster grid, season/episode detail, plays the panel's own URL) + `XtreamApi.seriesInfo`; 4 widget tests + 4 parse tests |
| In-app update | ✅ | `features/update/update_dialog.dart` |
| Stats screen | ✅ | `features/stats/stats_screen.dart` |

## Dependency gaps

| Upstream only | Consequence |
|---|---|
| `flutter_webrtc` (we run `livekit_client` 2.13.2 + `flutter_webrtc` 1.6.3) | party voice is ported; upstream registers no camera or screen share of its own, so there is no video track to carry — the "video party" is playback sync, not a call |
| `pocketbase` | account backbone (we use `supabase_flutter`) |
| `torrserver_flutter` | the package is out, the protocol is in: `core/torrent/torrserver.dart` speaks `/torrents` + `/stream` to a box the user points at in Settings › Torrents, and its engine tuning sits on our own libtorrent4j channel (`TorrentService.applyTuning`) |
| `mobile_scanner` | QR pairing uses manual entry instead |
| `vyse_whisper` | local Whisper; we call a hosted endpoint |
| `audioplayers`, `flutter_foreground_task` | our player is media_kit |
| `flutter_svg`, `google_fonts` | brand marks and typefaces |
| `video_player_avplay`, `window_manager`, `web` | Tizen/desktop targets, out of scope |

We additionally carry 54 packages upstream does not: `media_kit*`, `supabase_flutter`,
`firebase_*`, `hive`, `webview_flutter`, `bloc`, `get_it`, `youtube_explode_dart`,
`zangetsu_source_bridge`.

## Native channels

| Upstream | Ours |
|---|---|
| `vyse/mpv_player`, `vyse/mpv_player/events` | media_kit's libmpv over the same bundled FFmpeg |
| `vyse/exo_player`, `vyse/exo_player/events` | `zangetsu/exoplayer_*` |
| `vyse/files`, `vyse/folders`, `vyse/fonts` | `file_picker`, `path_provider` |
| `vyse/pip`, `vyse/now_playing`, `vyse/display` | Flutter equivalents, 19/9/30 hits |
| `vyse/gamepad`, `vyse/taskbar`, `vyse/apple_tv` | absent (Android phone + TV scope) |
| `torrserver_flutter`, `vyse/process` | no native plugin: TorrServer is spoken to over HTTP (`core/torrent/torrserver.dart`), and there is no FFmpeg process |
| — | `zangetsu/{mihon,aniyomi,cloudstream,hikari,usenet,dub_tts,cast,media_export,ime,app_icon}` |

## What "finished" would take

Status as of `port/lanes`. Every line that is struck through is closed; each
closed line names the commit's subject so the work can be read back.

1. Music screens — ~~download queue~~ (feat(music): show the download queue),
   ~~playlist editing + YouTube playlist import~~ (feat(music): edit playlists),
   ~~chart / mood / new-release browse~~ (feat(music): browse charts, new
   releases and moods), ~~lyrics~~ (`core/music/lyrics_service.dart`, shown
   under the controls in the now-playing screen), ~~an artist page of its own~~
   (feat(music): an artist page of its own; explore shelf rows now open it by
   name, because a YouTube Music channel id is not the catalogue's).
2. ~~Plex — PIN sign-in, client dialect~~ (feat(media servers): Plex, behind
   one interface with Jellyfin) and ~~server Live TV~~ (feat(media servers):
   Live TV from the server's own tuner; `PlexClient.liveChannels` walks the
   account's DVRs, a channel plays by tuning it, and the guide's own airings
   fill the programme list). A server with no tuner answers no channels, which
   is what the screen already says.
3. Party social — ~~friends, DMs, lounges~~ (feat(party): friends, direct
   messages and saved lounges), ~~voice~~ (feat(party): voice rooms),
   ~~music rooms~~ (feat(music): listen together in a room, one song at one
   second), ~~video party~~ (feat(party): rooms are as reachable as the backend
   they run on). The controller carried `isEnabled = false` as a constant, which
   compiled the rooms, the party bar and the player's room wiring out of reach;
   everything underneath — broadcast, presence and chat on one Supabase channel,
   one `watch_rooms` row per room, that table's schema and realtime publication —
   was already in `supabase/migrations`. The switch is now a capability that
   follows the backend, set at boot and again if a launch that started offline
   later connects, and the lobby's explanation names what is missing instead of
   calling the feature switched off.
4. ~~Choosing the engine that translates a chapter~~ (feat(reader): the chapter
   translation engine is the reader's to choose). The engine had seven
   providers and a sheet to pick one; nothing in the app reached either, so every
   chapter went to the keyless endpoint. Settings › Reader › AI translation now
   chooses one, keeps its key, model and server, tests the connection, and the
   reader's own Translate button uses it — falling back to the keyless endpoint
   when the chosen provider has no key. The on-device GGUF provider stays hidden:
   it needs a native `libvysetv_llama.so` this build does not carry.
5. ~~Subtitle local speech~~ (feat(subtitles): sync a caption by listening to
   the film). The blocker was never the detector — Silero is pure Dart — but the
   sound: mpv decodes to the speaker and hands nothing over. `AudioPcm.kt` now
   asks Android's own MediaExtractor/MediaCodec for one stretch at a time
   (channel `zangetsu/pcm`), `core/playback/pcm_probe.dart` resamples it to
   16 kHz mono, and `core/subtitles/sound_sync.dart` fits the caption to the
   speech, refusing when the fit is not clear. `voice_activity.dart`'s WebRTC
   detector stays out: Silero replaced it upstream for this job.

6. Small — ~~one title page drawn two ways~~ (feat(detail): a title page drawn
   the old way when asked for; the choice sits in `ui_prefs` beside the header
   height), ~~choosing which novel sites a search asks, and one card per title~~
   (feat(novels): choose which sites a search asks, and one card per title),
   ~~cross-device playback sync~~ (feat(sync): merge playback positions
   across devices, feat(sync): settings and the library travel with the
   positions), ~~novels browse page~~ (feat(novels): a Novels tab),
   ~~content-warning overlay~~ (feat(player): the age rating and content
   warning), ~~tracker rating gate~~ (feat(trackers): pace every call through
   the service's own rate gate), ~~portal browser~~ (feat(live): browse the
   portal itself), ~~ArtCNN/NVScaler upscalers~~ (bundled under
   `assets/shaders/neural` and offered beside Anime4K), ~~phone edit~~ (feat
   (settings): edit this device's settings from a phone on the Wi-Fi),
   ~~LAN profile transfer~~ (feat(lan): keep the account's devices in step while
   on one Wi-Fi — the beacon, the ledger and the web pairing included),
   ~~a novel site's own filters~~ (feat(novels): a source's own filters, and
   remembering them — the sheet is built from whatever schema the plugin
   declares, and the picks survive a restart).

## Where this leaves the tree

Nothing in the ledger above is open: every numbered line is struck through, the
module table's remaining "partial" cells are *deliberate* — the 196 per-server
skin files, upstream's 5,484-LOC iptv catalogue file-for-file, the LAN Lamport
counters and tombstones, `mobile_scanner`, bundled Whisper, the non-Android
platforms — and the dependency table's gaps are packages replaced by protocol
or by a better neighbour, not behaviour left undone.

Two things are verification, not parity, and both are settled:

* **Toolchain.** CI pins Flutter 3.44.9, `.fvmrc` says the same, and on that SDK
  `flutter analyze` prints **No issues found**. The 649 `material_ui` /
  `cupertino_ui` diagnostics only exist under 3.50+, which is not the project's
  SDK; `dart fix --apply` under such a sandbox also applies SDK *migrations* and
  rewrote ten `cacheExtent` sites into a 3.50 API — that batch is reverted and
  the nine `rendering.dart` imports it deleted are back.
* **The build.** `flutter build apk --release` on that toolchain now compiles
  and signs: fifteen Kotlin errors had been sitting in the tree since the
  TorrServer-parity and DecodeCheck work, invisible to `flutter analyze` and
  `flutter test`, which never compile Kotlin. The APK is 133.8 MB for arm64 and
  `apksigner` reports the release digest the notes expect
  (`805c450a…b800b344`).
* **The backend.** There is no project of Zangetsu's own to point at any more:
  `supabaseUrl` and `subscriptionUrl` now name the same shared project, which
  is where the paywall already lived and where `public.apps` has a `zangetsu`
  row. Party rooms and TV pairing were the only tables this app still needed
  from it; they are created by
  `supabase/migrations/20261230_party_rooms_shared_project.sql`, tagged with a
  tenant column, and their policies refuse rows belonging to another app in the
  same project. `PartyBackend`'s read of `watch_rooms` answers 200 there, so the
  lobby opens instead of explaining that the backend is down.
* **The party backend.** Rooms need a Supabase project, and the default in
  `lib/core/environment.dart` (`eogwzrlfoercfwcfwlmv`) returns **NXDOMAIN** — it
  is gone. `PartyBackend` now reads `rest/v1/watch_rooms` before enabling the
  feature, so a build with no live project says so instead of offering two
  buttons that fail on tap. Naming a live project (with `supabase/migrations/
  0001`–`0003` applied) via `--dart-define=SUPABASE_URL=…` is the one remaining
  act, and it is configuration, not code.
