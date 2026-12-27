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
| `screens/novel` | 4 | 3,635 | `features/reader/novel_reader_screen`, `features/novels/novels_screen`, detail | **Parity (browse tab added)** | Novels tab: search, Continue reading (`NovelHistory`), Favourites (`NovelFavorites`), one rail per LNReader source, source page with Popular/Latest paged (`lnr_latest`) — commit feat(novels). Upstream's per-source filter sheet and cross-source merge are not carried |
| `data/sources` | 30 | 14,785 | `core/{provider,mihon,aniyomi,mangayomi,lnreader,stremio,universal,scrapers_port}` | **Replaced** | engines + packs instead of 14 hardcoded source classes; 379/564 upstream hosts present |
| `data/manga`, `services/manga`, `screens/manga` | 26 | 7,692 | `core/{mihon,aniyomi,mangayomi}`, `features/reader`, `features/downloads` | **Replaced** | 0% name carry-over by design; chapter download screen present |
| `data/trackers` | 16 | 4,594 | `core/tracker` (13 files) | **Rewritten, near parity** | Trakt, MAL, Kitsu, Shikimori, Simkl, MangaBaka + upstream's `rate_gate.dart` copied verbatim and wired as a host-keyed Dio interceptor (`TrackerRateGate`): 25/min AniList, 1 s serial Trakt and Simkl, `x-ratelimit-*` and `Retry-After` honoured. Secrets stay out of Dart on purpose |
| `data/subtitles` | 14 | 4,192 | `core/playback/{online_subtitle_search,subtitlecat_source,subtitle_download_service}` | **Partial** | OpenSubtitles + SubtitleCat only; upstream's `silero_vad`, `sound_sync`, `voice_activity` (local audio→subtitle) absent |
| `data/playback` | 11 | 4,114 | `core/playback`, `features/player` | **Partial** | 40% strings; stream proxy, resume, reports present; upstream's outside-playback routing untested |
| `data/party` + `screens/party` | 32 | 14,328 | `features/watch_together` (16 files) | **Partial — rooms, friends, voice, music** | sync rooms, friends, DMs, lounges, voice (LiveKit), music rooms; lounges' own social feed not carried |
| `data/lan_sync` | 2 | 2,869 | `core/pair/pair_protocol.dart`, `core/phone_link/phone_link_transfer.dart` | **Minimal** | one-shot only: a pair code, and pulling another device's settings bundle by address and code from Phone Link. Upstream's continuous replication — UDP beacons, HMAC'd HTTP, Lamport counters, tombstones, per-category opt-in — is a subsystem of its own and is not carried |
| `data/account` | 3 | 1,808 | `features/auth`, `core/supabase` | **Replaced** | Supabase instead of PocketBase; upstream's cross-device settings sync has no counterpart (`core/music/music_sync` only) |
| `data/discord` | 4 | 1,324 | `core/discord` (6 files) | **Parity** | OAuth PKCE, gateway, presence |
| `data/phone_edit` | 3 | 1,583 | `core/phone_link` (5 files) + `features/settings/phone_link_screen.dart` | **Ported on its own transport** | upstream pairs a 16-character code over its account server, sealed with AES-GCM in the browser via WebCrypto, so the server relays but cannot read. Ours serves the page from the device's own `HttpServer` on the LAN and needs no server at all: six-digit code, five wrong tries then a one-minute lock, page and stores both in the app. Same effect (nine settings edited from a phone, plus pulling another device's setup); both show a QR — ours points at the device's own address, upstream's at its server |
| `data/downloads` | 3 | 1,504 | `features/downloads` (7 files, 4,536 LOC) | **Parity** | episode + chapter download screens |
| `data/live_tv`, `services/iptv`, `screens/live_tv` | 27 | 13,696 | `core/live` (8 files), `features/live` (9 files) | **Rewritten, partial** | Xtream, M3U, EPG, DVR, catch-up, parental, sports, and the portal itself (`features/live/portal_browser_screen.dart`: Live/Films/Series tabs, panel categories, season and episode detail). Upstream's 5,484-LOC `services/iptv` catalogue is not carried file-for-file |
| `media_servers/*` | 203 | 49,278 | `core/media_server` (4 files, `PlexClient` included), `features/media_servers` (7 files) | **Partial — Jellyfin, Emby, Plex** | libraries, resume, next-up, playback report, server Live TV (`jellyfin_client.liveChannels`); Plex's DVR/guide stays out (`PlexClient.liveChannels` answers empty). The other 196 upstream files are per-server skins, not behaviour |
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
| Server Live TV | ✅ | `jellyfin_client.liveChannels` (/LiveTv/Channels + /LiveTv/Programs). Plex's DVR stays out — it is a different API and `PlexClient.liveChannels` answers empty |
| Party rooms + playback sync | ✅ | `watch_together/watch_room_service.dart` |
| Party friends / DMs / lounges / music rooms / voice | ✅ | `features/watch_together/party_friends_screen.dart`, `ui/watch_party_lobby_screen.dart`; voice over `livekit_client` 2.13.2 — `test/features/watch_together/party_voice_test.dart`; music rooms — `features/watch_together/party_music_session.dart` + `features/music/music_party.dart`, reached from the now-playing screen, 19 tests across `test/features/watch_together/party_music_session_test.dart` and `test/features/music/music_party_sheet_test.dart` |
| Music playlist import | ✅ | `features/music/music_playlist_screen.dart` (import path) |
| Music artist / album pages | ✅ | `core/music/yt_music.dart` shelves + `features/music` pages |
| Music downloads screen | ✅ | `features/music/music_downloads_screen.dart` |
| Music charts / moods rows | ✅ | `YtMusic.charts()` / `shelvesPage` surfaced in `features/music` |
| Manga chapter downloads | ✅ | `features/downloads/chapter_downloads_screen.dart` |
| Novel EPUB import | ✅ | 21 hits |
| LNReader sources | ✅ | `core/lnreader` (43 references) |
| Manga page translation | ✅ | `features/reader/manga_page_translation_*` |
| Cross-device settings sync | **Partly** | `core/sync/cross_device_sync.dart` merges playback positions across the account's devices (further-along mark wins, hand-set watched flags survive). Upstream's `account_sync.dart` replicates arbitrary per-kind/per-key settings with change listeners; that half is not carried |
| Portal browser (Xtream VOD browse) | ✅ | `features/live/portal_browser_screen.dart` (Live / Movies / Series tabs, the panel's categories, poster grid, season/episode detail, plays the panel's own URL) + `XtreamApi.seriesInfo`; 4 widget tests + 4 parse tests |
| In-app update | ✅ | `features/update/update_dialog.dart` |
| Stats screen | ✅ | `features/stats/stats_screen.dart` |

## Dependency gaps

| Upstream only | Consequence |
|---|---|
| `flutter_webrtc` (we run `livekit_client` 2.13.2 + `flutter_webrtc` 1.6.3) | party video rooms; voice is ported |
| `pocketbase` | account backbone (we use `supabase_flutter`) |
| `torrserver_flutter` | TorrServer bridge absent; its engine tuning is ported onto our own libtorrent4j channel (`TorrentService.applyTuning`) |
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
| `torrserver_flutter`, `vyse/process` | absent (no TorrServer, no FFmpeg process) |
| — | `zangetsu/{mihon,aniyomi,cloudstream,hikari,usenet,dub_tts,cast,media_export,ime,app_icon}` |

## What "finished" would take

Status as of `port/lanes`. Every line that is struck through is closed; each
closed line names the commit's subject so the work can be read back.

1. Music screens — ~~download queue~~ (feat(music): show the download queue),
   ~~playlist editing + YouTube playlist import~~ (feat(music): edit playlists),
   ~~chart / mood / new-release browse~~ (feat(music): browse charts, new
   releases and moods), ~~lyrics~~ (`core/music/lyrics_service.dart`, shown
   under the controls in the now-playing screen). Remaining: an artist page of
   its own — artists are rows in the explore shelves today, with nowhere to go.
2. ~~Plex — PIN sign-in, client dialect~~ (feat(media servers): Plex, behind
   one interface with Jellyfin) and ~~server Live TV~~ (feat(media servers):
   Live TV from the server's own tuner). Plex Live TV stays out: its DVR and
   guide are a different API, and `PlexClient.liveChannels` answers empty.
3. Party social — ~~friends, DMs, lounges~~ (feat(party): friends, direct
   messages and saved lounges), ~~voice~~ (feat(party): voice rooms),
   ~~music rooms~~ (feat(music): listen together in a room, one song at one
   second). Video party itself ships switched off (`WatchTogetherController
   .isEnabled` is false); the listening room does not depend on that flag, so it
   works in this build.
4. Subtitle local speech — `silero_vad` + `sound_sync` + `voice_activity`.
   Blocked, and not on the detector: upstream's Silero is pure Dart already
   (`silero_vad.dart`, 254 lines, weights read from whisper.cpp's ggml file).
   What is missing underneath is the sound. `sound_listener.dart` decodes a
   stretch of a film to 16 kHz mono PCM through upstream's own mpv binding
   (`lib/mpv/mpv.dart`), an audio-only core that writes a file far faster than
   real time. Our player is media_kit, which plays through libmpv but exposes no
   decode-to-file tap; without one there is no PCM to detect speech in. A port
   needs either a native PCM tap beside media_kit or an FFmpeg-backed decode
   step, and this build ships neither, so the feature stays out rather than
   shipping a detector that never hears anything.
5. Small — ~~cross-device playback sync~~ (feat(sync): merge playback positions
   across devices), ~~novels browse page~~ (feat(novels): a Novels tab),
   ~~content-warning overlay~~ (feat(player): the age rating and content
   warning), ~~tracker rating gate~~ (feat(trackers): pace every call through
   the service's own rate gate), ~~portal browser~~ (feat(live): browse the
   portal itself), ~~ArtCNN/NVScaler upscalers~~ (bundled under
   `assets/shaders/neural` and offered beside Anime4K), ~~phone edit~~ (feat
   (settings): edit this device's settings from a phone on the Wi-Fi). Still
   open: LAN profile transfer (`data/lan_sync` upstream is 2.9k lines of
   paired-peer sync with its own beacon, ledger and web pairing — a subsystem,
   not a lane).
