# Shash Music

A smooth, free and open source music player for Windows, built with Flutter. Your music stays on your PC.

![Albums](docs/screenshots/albums.png)

## Download

Get the latest version from the [Releases page](../../releases/latest).

- **Installer:** run the setup file, if one is listed.
- **Portable:** extract the whole zip, then run `shash_music.exe`.

Requires 64-bit Windows. The app is not code-signed, so Windows SmartScreen may warn you: choose **More info**, then **Run anyway**, only if you downloaded it from this repository.

## Screenshots

| Now Playing | Album | Artist |
| --- | --- | --- |
| ![Now Playing](docs/screenshots/now-playing.png) | ![Album page](docs/screenshots/album-page.png) | ![Artist page](docs/screenshots/artist-page.png) |

## Features

**Library**
- Scan your music folders (FLAC and other common formats)
- Albums, Tracks, Artists, Folders and Playlists views
- Search grouped into albums, artists and tracks
- Sort by Date Added, Year or A-Z, ascending or descending
- Playlists, Liked songs and listening history
- Built-in tag editor

**Now Playing**
- Moving fluid background coloured from the album art, plus solid colour and custom image backgrounds
- Synced lyrics read from your songs, with font, size, colour and alignment settings
- Optional online lyrics from [LRCLIB](https://lrclib.net), off by default
- Wave seek bar, queue, shuffle, repeat and fullscreen

**Audio**
- Playback powered by libmpv
- Equalizer, pitch, crossfade, ReplayGain and sleep timer

**Windows**
- Media keys and Windows media controls
- Remembers your settings, last song, queue and window
- Accent colours and dark themes

**Coming later:** miniplayer.

## Privacy

No account, no ads, no payments. The only optional network use is online lyrics, which stays off until you turn it on. See [PRIVACY.md](PRIVACY.md) and [TERMS.md](TERMS.md).

## Build from source

You need Windows, the Flutter version pinned in `.github/workflows`, and Visual Studio with "Desktop development with C++".

```bash
flutter pub get
flutter test
flutter build windows --release
```

The app is created in `build\windows\x64\runner\Release\`.

## Inspiration

Inspired by [Harmonoid](https://github.com/harmonoid/harmonoid), one of the best music players. Shash Music is an independent project with its own code and assets. It is not affiliated with or endorsed by Harmonoid.

## Author

Made by **Shashwat Kushwaha**: [GitHub](https://github.com/Shashwatk10) · [LinkedIn](https://www.linkedin.com/in/shashwat-kushwaha/)

## License

[GPL-3.0-only](LICENSE). Third-party components are listed in [THIRD_PARTY_LICENSES](THIRD_PARTY_LICENSES). Album artwork and lyrics visible in screenshots belong to their respective owners and are not covered by this license.
