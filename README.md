# India TV Neo

A refreshed Flutter interface for the open-source Indian IPTV app. India TV Neo remains an M3U streaming player: it does not host, upload, or distribute video content. Streams are loaded from the third-party playlist sources configured in `data/streams.csv`.

## Features

- Browse the existing M3U playlist catalogue.
- Search channels within a loaded playlist.
- Play live streams with the existing Chewie and Flutter `video_player` stack.
- Full-screen playback, mute and playback controls supported by the player.
- Save favorite channels locally on the device.
- Reopen recently watched channels.
- Dark Material 3 interface with responsive layouts for mobile and larger screens.
- Loading, offline, and playback-error states with retry actions.

## Build

Install the Flutter SDK and Android toolchain, then run:

```sh
flutter pub get
flutter analyze
flutter build apk --release
```

The release APK is generated at `build/app/outputs/flutter-apk/app-release.apk`.

## Stream sources and disclaimer

This app is a simple M3U streaming player. It does not host or provide media content. Streams come from third-party sources and their availability and rights are controlled by those providers. Use only streams you are authorized to access.

The default channel catalogue is maintained externally by [iptv-org/iptv](https://github.com/iptv-org/iptv) and referenced through `data/streams.csv`.

## Upstream project

This repository is a fork of [kananinirav/Indian-IPTV-App](https://github.com/kananinirav/Indian-IPTV-App). The original stream catalogue, provider, channel models, and Android project structure are retained, while the application UI and player experience have been refreshed.
