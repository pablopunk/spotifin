<img src="./assets/readme-header.png" height="56" alt="Spotifin" />

Spotifin is a free, open-source, Spotify-style music player that connects to your existing Jellyfin library. It aims to be your goto player EVERYWHERE.

> [!IMPORTANT]
> This app is highly vibecoded and if you are not fine with that, please don't use it.

> [!WARNING]
> This is a work in progress. Expect bugs. We are not even in alpha.

## Features

- 🌍 **Everywhere** — web, iOS, Android, macOS, Windows, and Linux
- ⚡ **Instantly opens** — starts from your saved library and plays downloads without a connection
- 🎤 **Synced lyrics** — from Jellyfin and LRCLIB, following along as you listen
- 🎲 **Daily mixes** — auto-generated from your tags, refreshed every day
- 📡 **Remote play** — control other devices or hand off playback mid-song
- 🚘 **CarPlay** — browse recent tracks and shuffle-play your full library
- 🪟 **Mini player** — an always-on-top desktop window with lyrics, queue, and history (macOS)
- ⬇️ **Downtify** — add songs from outside your library in one click

## Download

| Platform | How |
| --- | --- |
| ⭐ **Web — start here** | **[spotifin.app](https://spotifin.app)** — your library, all features, even downloads, on every device, no install |
| 📱 iPhone / iPad | [Add to AltStore PAL](https://altstore.io/source/pablopunk.github.io/altstore/apps.json?app=com.pablopunk.spotifin), or [`.ipa` from Releases](https://github.com/pablopunk/spotifin/releases) → sideload with [Sideloadly](https://sideloadly.io) |
| 🤖 Android | [APK / AAB from Releases](https://github.com/pablopunk/spotifin/releases) |
| 🍎 macOS | [signed universal zip from Releases](https://github.com/pablopunk/spotifin/releases) |
| 🪟 Windows | [x64 zip from Releases](https://github.com/pablopunk/spotifin/releases) |
| 🐧 Linux | [AppImage (x64 + arm64) from Releases](https://github.com/pablopunk/spotifin/releases) |

| Artwork-driven UI |
| -------- |
| <img src="assets/screenshots/demo.gif" width="100%" alt="Spotifin demo" /> |

| iPhone Duo (open) | iPhone Duo (half folded) |
| -------- | -------- |
| ![iPhone Duo open](assets/screenshots/duo-open.png) | ![iPhone Duo half folded, player on the right](assets/screenshots/duo-split.png) |

| iPhone Duo (closed) | ✨ COVERFLOW IS NOT DEAD BABY! ✨ |
| -------- | -------- |
| ![iPhone Duo closed](assets/screenshots/duo-closed.png) | ![Coverflow on a sideways phone](assets/screenshots/duo-coverflow.png) |


| Remote play! |
| -------- |
| ![Web screenshot](assets/screenshots/remote%20play.png) |

| Desktop mini player, always on top | Lyrics | Queue |
| -------- | -------- | -------- |
| ![Mini player](assets/screenshots/mini-player.png) | ![Mini player with lyrics](assets/screenshots/mini-player-lyrics.png) | ![Mini player with queue](assets/screenshots/mini-player-queue.png) |


## *Download songs* to your library with the [Downtify](https://downtify.henriquesebastiao.com/) integration

Select your Downtify server and search results will include Downtify songs you can add to your library with one click.

| Downtify config | Downtify integration |
| -------- | -------- |
| ![Downtify config](assets/screenshots/downtify-config.jpg) | ![Downtify integration](assets/screenshots/downtify-search.jpg) |

## Shipping

See the release guide for [internal iOS builds on TestFlight](.agents/skills/release/SKILL.md#ios-testflight) and [production iOS releases through AltStore PAL](.agents/skills/release/SKILL.md#ios-altstore-pal).

## License

Spotifin is licensed under the [GNU Affero General Public License v3.0](LICENSE).
