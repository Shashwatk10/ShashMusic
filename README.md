<p align="center">
  <img src="assets/branding/logo.png" width="128" alt="Shash Music Logo" />
</p>

<h1 align="center">Shash Music (v1.0.0)</h1>

<p align="center">
  A local-first, offline-capable Adaptive music player for Windows 10/11 x64.<br/>
  Created by <a href="https://github.com/Shashwatk10">Shashwat Kushwaha</a> (<a href="https://www.linkedin.com/in/shashwat-kushwaha/">LinkedIn</a>) · Licensed under <a href="LICENSE">GPL-3.0-only</a>
</p>

---

> **SmartScreen Notice:** Unsigned Windows builds may trigger a Windows SmartScreen prompt (*"Windows protected your PC"*). To launch it, click **More info** → **Run anyway**, or build directly from source below.

## Features

- **Local-First & Offline:** Plays local FLAC, MP3, M4A, AAC, OGG, Opus, WAV, WMA, AIFF, APE, and WV files via `media_kit` (`libmpv`) with SQLite library indexing (`library.db`). Upgrades from `v0.1.0` / `v0.2.0` preserve your library, playlists, and settings.
- **Library Views & Unified Search:** Opens on Tracks (table and grid views), plus Albums grid, Artists, Folders browser, Playlists (*Liked songs*, *History*, M3U/M3U8 import & export), Album/Artist/Genre detail pages, `Year` / `A-Z` / `Date Added` sorting, and a debounced unified Search overlay across Albums, Artists, and Tracks.
- **Now Playing:** `AnimatedMeshGradient` fluid background derived from cover art colors, static solid color & Settings-configured custom image modes, instant open/close switching, borderless fullscreen (`F11`/`F`/`Esc`), shared `WaveSeekBar`, clickable artist links, `+` playlist button, and Liquid Glass miniplayer notice.
- **Lyrics & Customization:** Embedded ID3 `SYLT`/`USLT`, Vorbis/FLAC, MP4, and local `.lrc` sidecar timestamps (including enhanced word sync), plus customizable lyrics visibility, font size range (`12–128`), `Left` / `Middle` / `Right` alignment, searchable system & user font picker (`FontLoader`), text color, and border color.
- **Audio Controls:** Independent speed and pitch (`PlayerConfiguration(pitch: true)` + `scaletempo` + `lavfi` EQ), volume boost, dual-player crossfade, ReplayGain, exclusive audio switch, 10-band equalizer, sleep timer, and safe copy-swap tag editor (accessible directly from the header).
- **Windows Integration:** Native C++/WinRT System Media Transport Controls (SMTC), taskbar playback progress, Win32 file/folder picker, Recycle Bin delete, Explorer reveal, and window size/position restore.

## Download & Install (Windows 10/11 x64)

1. Download `ShashMusic-1.0.0-windows-x64-portable.zip` and `SHA256SUMS.txt` from the [GitHub Releases](https://github.com/Shashwatk10/ShashMusic/releases) page.
2. *(Optional)* Verify the checksum in PowerShell:
   ```powershell
   Get-FileHash .\ShashMusic-1.0.0-windows-x64-portable.zip -Algorithm SHA256
   ```
3. Extract the zip archive to any folder (e.g. `C:\Apps\ShashMusic\`).
4. Run `shash_music.exe`.

## Build from Source (Windows 10/11 x64)

### Prerequisites
- [Flutter SDK](https://docs.flutter.dev/get-started/install/windows) (3.x+)
- Visual Studio 2022 (or Build Tools) with **Desktop development with C++**
- Windows **Developer Mode** enabled (`start ms-settings:developers`) for plugin symlink support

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

To run static analysis and tests:
```powershell
flutter analyze --no-fatal-infos
flutter test
```

## Online Lyrics Privacy Note

Shash Music collects **no telemetry, analytics, or personal data**. If you opt in to **Find missing lyrics online** (off by default), the app queries [LRCLIB](https://lrclib.net) using only the track title, artist, album, and duration, and caches results locally in `lyrics.db`. Disabling this option disables all network requests.

## Credits & Legal

- **Author:** Shashwat Kushwaha — [GitHub](https://github.com/Shashwatk10) · [LinkedIn](https://www.linkedin.com/in/shashwat-kushwaha/)
- **License:** [GPL-3.0-only](LICENSE)
- **Privacy Policy:** [PRIVACY.md](PRIVACY.md)
- **Terms of Use:** [TERMS.md](TERMS.md)
- **Third-Party Licenses:** [THIRD_PARTY_LICENSES](THIRD_PARTY_LICENSES)
