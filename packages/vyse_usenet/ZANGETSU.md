# vendored from VyseTV 1.1.8

The engine program, its Go source and the archives the Android build unpacks are
copied unchanged from `packages/vyse_usenet` at VyseTV 1.1.8. Zangetsu ships
Android only, so what was left behind is what only other platforms built:

- `apple/`, `ios/`, `linux/`, `macos/`, `windows/`, `webos/` and their
  `flutter.plugin.platforms` entries — the engine there is a linked library or a
  program next to the app, none of which an Android build produces.
- `binaries/vyse-usenet-{linux,darwin,windows,tizen,webos,ios,tvos}*` — the
  Android build unpacks only the three `android-*` archives.

`VyseUsenetPlugin.kt` and `android/build.gradle` are untouched: the gradle task
still checks each archive against `binaries/manifest.json` before unpacking it
into `jniLibs/<abi>/libvyse_usenet.so`.
