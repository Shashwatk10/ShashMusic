<p align="center">
  <img src="assets/branding/logo.png" width="112" alt="Shash Music logo" />
</p>

<h1 align="center">Shash Music</h1>

<p align="center">
  A local-first, offline music player for Windows built with Flutter. Your music stays on your PC.
</p>

![Albums](docs/screenshots/albums.png)

## Download

Get the portable build from the [Releases page](../../releases/latest), or [build from source](#build-from-source) below.

- Extract the full `.zip` archive to a folder and run `shash_music.exe`.

Requires 64-bit Windows (10 or 11). Because the app is not code-signed, Windows SmartScreen may show a warning ("Windows protected your PC"). Choose **More info**, then **Run anyway**, only if you downloaded it from this repository.

## Screenshots

| Now Playing | Album | Artist |
| --- | --- | --- |
| ![Now Playing](docs/screenshots/now-playing.png) | ![Album page](docs/screenshots/album-page.png) | ![Artist page](docs/screenshots/artist-page.png) |

## Features

**Library**
- Scan local music folders (FLAC, MP3, M4A, AAC, OGG, Opus, WAV, WMA, AIFF, APE, WV)
- Albums, Tracks, Artists, Folders, and Playlists views
- Search grouped into albums, artists, and tracks
- Sort by Date Added, Year, or A-Z (ascending or descending)
- Custom playlists, Liked songs, and listening history (plus M3U/M3U8 import and export)
- Built-in tag editor

**Now Playing**
- Moving fluid background coloured from the album art, plus solid colour and custom image modes
- Synced lyrics read from your files and local `.lrc` sidecars, with font, size, colour, and alignment settings
- Optional online lyrics from [LRCLIB](https://lrclib.net) (off by default)
- Wave seek bar, queue, shuffle, repeat, and borderless fullscreen

**Audio**
- Playback powered by libmpv
- 10-band equalizer, speed and pitch control, crossfade, ReplayGain, volume boost, and sleep timer

**Windows**
- Media keys and Windows media controls
- Remembers your settings, last song, queue, and window size/position
- Accent colours and dark themes
- Miniplayer preview card (full miniplayer coming in a later update)

## Privacy

No accounts, no ads, no analytics, and no payments. Everything stays on your PC in `%LOCALAPPDATA%\ShashMusic`. The only optional network feature is online lyrics, which stays off until you turn it on. See [PRIVACY.md](PRIVACY.md) and [TERMS.md](TERMS.md).

## Build from source

You need 64-bit Windows, the Flutter version pinned in [`.github/workflows/windows-build.yml`](.github/workflows/windows-build.yml), and Visual Studio with **Desktop development with C++**.

```bash
flutter pub get
flutter test
flutter build windows --release
```

The app is built in `build\windows\x64\runner\Release\`.

## Inspiration

Inspired by [Harmonoid](https://github.com/harmonoid/harmonoid), one of the best music players. Shash Music is an independent project with its own code and assets. It is not affiliated with or endorsed by Harmonoid.

## Author

Made by **Shashwat Kushwaha**: [GitHub](https://github.com/Shashwatk10) · [LinkedIn](https://www.linkedin.com/in/shashwat-kushwaha/)

## License

[GPL-3.0-only](LICENSE). Third-party components are listed in [THIRD_PARTY_LICENSES](THIRD_PARTY_LICENSES).

Album artwork and lyrics visible in screenshots belong to their respective owners and are not covered by this license.
