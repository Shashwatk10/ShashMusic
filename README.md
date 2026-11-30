<p align="center">
  <img src="assets/branding/logo.png" width="128" alt="Shash Music Logo" />
</p>

<h1 align="center">Shash Music (v0.1.0 Beta)</h1>

<p align="center">
  A local-first, offline-capable Material 3 music player for Windows 10/11 x64.<br/>
  Created by <a href="https://github.com/Shashwatk10">Shashwat Kushwaha</a> · Licensed under <a href="LICENSE">GPL-3.0-only</a>
</p>

---

> **Beta Notice:** Shash Music is currently in **v0.1.0 beta**. Unsigned Windows builds/installers may trigger a Windows SmartScreen warning ("Windows protected your PC") until code-signed.

## Features

- **Local-First & Offline:** Plays your local FLAC, MP3, M4A, AAC, OGG, Opus, WAV, WMA, AIFF, APE, and WV files via `media_kit` (`libmpv`) with SQLite library indexing. No accounts, ads, telemetry, or automatic updates.
- **Library Views:** Albums grid, virtualized Tracks table, Artists, Folders browser, Playlists (with built-in *Liked songs* and *History*, plus M3U/M3U8 import & export), Album/Artist/Genre detail pages, and live search.
- **Now Playing Showpiece:** Custom GLSL fluid shader background derived from album art colors, calm gradient & custom image modes, shared animated `WaveSeekBar`, fullscreen mode, and rising cover transition.
- **Lyrics:** Embedded ID3 `SYLT`/`USLT`, Vorbis/FLAC `SYNCEDLYRICS`/`LYRICS`, MP4, and LRC timestamps (including multi-timestamp & enhanced word sync), plus optional [LRCLIB](https://lrclib.net) lookup cached locally in `lyrics.db`.
- **Audio Controls:** Speed, pitch, volume boost, dual-player crossfade, ReplayGain, exclusive audio switch, 10-band equalizer, sleep timer, and safe copy-swap tag editor.
- **Windows Integration:** Native Win32 file/folder picker, Recycle Bin delete, Explorer reveal, taskbar progress, and close-to-quit.

## Build from Source (Windows 10/11 x64)

### Prerequisites
- [Flutter SDK](https://docs.flutter.dev/get-started/install/windows) (3.x+)
- Visual Studio 2022 (or Build Tools) with **Desktop development with C++**

### Commands
```powershell
git clone https://github.com/Shashwatk10/ShashMusic.git
cd ShashMusic
flutter pub get
flutter run -d windows
```

To build a standalone release folder:
```powershell
flutter build windows --release
```
The compiled executable and required DLLs will be in `build\windows\x64\runner\Release\`.

To run tests and static analysis:
```powershell
flutter analyze
flutter test
```

## Privacy & Legal

- **License:** [GPL-3.0-only](LICENSE) — Copyright (C) 2026 Shashwat Kushwaha
- **Privacy Policy:** [PRIVACY.md](PRIVACY.md) — No telemetry or servers; optional LRCLIB requests are off by default until enabled.
- **Terms of Use:** [TERMS.md](TERMS.md)
- **Third-Party Licenses:** [THIRD_PARTY_LICENSES](THIRD_PARTY_LICENSES)
