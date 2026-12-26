# Zangetsu 2.3.48

Everything on `port/lanes` since it diverged from `main` at `00c8f67`, in one
batch: the VyseTV ports that were already on the branch, and the localization
work that finished them.

> The batch note: the section headings below are the ones this lane has been
> using. `docs/lanes/lane-c-ship.md` is not in the tree — not on `main`, not on
> `port/lanes` — so this grouping is a proposal, not a copy. Say the word and
> it gets regrouped to whatever that document actually specifies.

## Highlights

- **Usenet.** Search the Newznab indexers you own from the device, and play
  what they find over your own NNTP provider, straight to the player.
- **Jellyfin and Emby.** Sign in to a media server, browse its libraries, pick
  up Continue watching, and watch a season at a time. The app reports playback
  back as it goes.
- **Music, translation and reading.** VyseTV's music engine, on-device
  translation through a local llama model, and an EPUB reader with a novel
  library.
- **Every screen now speaks all eleven languages**, including the two features
  that shipped English-only.

## Usenet

- The engine and its Android plugin are the upstream ones; the Dart layer is
  ported with its seams rewritten onto this app's settings, network stack and
  player.
- Screens for the hub, providers and indexers, filters and engine limits, and a
  search that hands what you pick straight to the player. Settings carries the
  entry, and the settings search finds them.
- The sources sheet now offers a **Usenet row** when no scraper has the title,
  carrying title, year and season into the search already filled in.

## Media servers

- **Sign-in** for Jellyfin and Emby, with the signed-in servers kept in the
  keychain.
- **Browse**: libraries, Continue watching, Next up, items and episodes.
- **Playback**: a static stream when the container is one the player reads as
  it is, an HLS transcode otherwise. The token travels in a header, not in a
  signed URL.
- **Reporting**: started, position, paused and stopped reach the server, so its
  Continue watching row moves with you instead of only the local resume point.
  The session only opens on a real position tick, so a source sweep cannot
  create a row for a link you never chose.
- **Search** runs on the server, debounced, and replaces the rows; clearing the
  field brings them back.
- **Seasons** are listed one at a time behind chips, so choosing one asks for
  that season's episodes rather than every episode the show ever had. A server
  that returns no seasons falls back to the flat list.
- A static stream resumes where the server stopped.

## Music, translation and reading

- The music engine arrives with its net, prefs, sync, audio player and download
  queue, on `media_kit` rather than upstream's own mpv channel.
- Translation runs locally through llama FFI, with a model manager and its
  settings.
- The EPUB reader and novel library use this app's file picker, and refuse on
  TV where there is no picker.

## Localization

- **116 keys** added across four batches and translated into Arabic, German,
  Spanish, French, Indonesian, Italian, Japanese, Portuguese, Turkish,
  Simplified Chinese and Traditional Chinese: 87 for the Usenet and
  media-server screens, then 10, 12 and 7 lifted out of the radio, sports,
  reader, paywall, settings, admin, audiobook and YouTube rows.
- `untranslated.txt` is empty: no key falls back to English in any locale.
- The YouTube topic rows are named where they are built and translated where
  they are drawn, because the provider that builds them has no widget context.
  A test walks the provider's list, so a renamed row fails the suite instead of
  leaking English.

## Under the hood

- `scripts/gen_l10n.sh` generates and then restores the three explicit
  `Global*Localizations.delegate` entries the app needs, and
  `scripts/check_l10n_delegates.sh` fails loudly when a bare `flutter pub get`
  puts the spread form back. Two runs in a row leave the tree clean.
- `scripts/l10n_literal_audit.py` went from 60 reported literals to 0: 26 were
  never UI, and the rest are keys now.
- The dead `YtMusic.search()` path is gone: nothing called it and nothing
  rendered its results, and it held the last untranslatable string.

## Verified on this batch

- `flutter analyze`: no errors, no warnings.
- `flutter test test/l10n`: 6 passing; with `test/features/settings`, 79.
- `python3 scripts/l10n_literal_audit.py`: `0 non-data literal(s)`.
- `bash scripts/gen_l10n.sh`: idempotent, delegates intact.
