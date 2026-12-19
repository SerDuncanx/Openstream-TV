# Openstream TV

![Openstream TV](assets/images/openstream_tv_header.png)

Stable release: `2.2.1`.

A lightweight Flutter IPTV player for Android phones, Android TV, and Fire TV. Openstream TV does not host, upload, or distribute video content: it plays M3U playlists and the built-in playlist sources configured by the app.
## Download
https://github.com/SerDuncanx/Openstream-TV/releases/download/v2.2.1/app-release.apk

## Features

- Browse the built-in live TV and sports playlist catalogue.
- Add custom M3U/M3U8 playlists by HTTP(S) URL.
- Import local `.m3u` and `.m3u8` files; imported files are copied into app-private storage for later use.
- Search channels, save favorites, and reopen recently watched channels.
- Play live streams through the existing Chewie and Flutter `video_player` stack.
- Landscape/full-screen playback, loading/error/retry states, and remote play/pause handling.
- TV layout with D-pad focus navigation and a Leanback launcher entry point.
- Android TV and Fire TV compatible manifest declarations and supplied Openstream TV TV launcher banner.

## Build

The project is pinned to Flutter 3.29.3 for its current Android Gradle configuration.

```sh
flutter pub get
flutter analyze --no-fatal-infos
flutter build apk --release
```

The APK is generated at `build/app/outputs/flutter-apk/app-release.apk`.

## Playlist sources and disclaimer

This app is an M3U player. It does not host or provide media content. Built-in and custom stream URLs are supplied by third parties. Only add playlists and streams you are authorized to access; availability, licensing, and content rights remain the responsibility of the source provider.

The built-in playlist catalogue is maintained externally and referenced through `https://iptv-org.github.io/iptv/index.m3u`.

## Upstream

This repository began as a fork of [kananinirav/Indian-IPTV-App](https://github.com/kananinirav/Indian-IPTV-App). The original channel catalogue, playlist models, and streaming flow are retained and extended.
