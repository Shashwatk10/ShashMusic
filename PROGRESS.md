# Shash Music — Progress

## Status: Milestone 4 (Features) — Starting

## Milestones
- [x] **1. Core**: project, window, logo icon, theme, Win32 file/folder picker, scanner, database, Albums and Tracks (sorting, Play all, Shuffle, playback), queue, bottom bar, close-to-quit, unit tests.
- [x] **2. Showpiece**: Now Playing (`NowPlayingScreen`), rising/Hero transition, `WaveSeekBar`, fluid fragment shader (`shaders/fluid_bg.frag`) + `PaletteService` + gradient/image backgrounds, embedded lyrics parser (`SYLT`/`USLT`/Vorbis/MP4/LRC) + `LyricsView` + `LyricsControlPanel`, fullscreen toggle.
- [x] **3. Library complete**: `ArtistsView`, `FoldersView`, `PlaylistsView` (Liked, History, create, M3U import/export), `AlbumPage`, `ArtistGenrePage`, `QueueDialog`, full `TrackMenu` (Play next, Add to queue, Add to playlist, Show album/artist, Show in file manager, File info, Refresh, Delete to Recycle Bin), `ArtistLinks` & 5A navigation, live TitleBar search.
- [ ] **4. Features**: settings, About, online lyrics, audio panel, equalizer, crossfade, tag editor, media keys, remaining system behavior.
- [ ] **5. Polish**: motion, resizing, every display size, performance, section 13 checks.

## Architecture & Key Decisions
- **Audio**: `media_kit ^1.2.6` + `media_kit_libs_windows_audio` (libmpv).
- **Database**: `sqlite3` directly in `%LOCALAPPDATA%\ShashMusic\library.db` (WAL mode, foreign keys).
- **Tags**: `flutter_taglib ^1.6.0` (`TagLibFile.open`) for reading/writing tags and cover art.
- **Platform**: `PlatformBridge` (`lib/platform/win32_platform_bridge.dart`) for Win32 file/folder dialogs, Recycle Bin, and Explorer reveal.
- **Shaders & Palette**: `shaders/fluid_bg.frag` (FBM domain warp + dithering + 800ms palette cross-fade) + `PaletteService` isolate quantization.
- **Lyrics**: `LyricsParser` (binary ID3 SYLT, FLAC Vorbis `SYNCEDLYRICS`/`LYRICS`, TagLib properties, LRC multi-timestamp + enhanced word timestamps).

## How to Run
```powershell
flutter pub get
flutter run -d windows
```

## Next Step
Milestone 4:
1. Settings screen (`SettingsScreen` + `AboutPage` showing `LICENSE`, `TERMS.md`, `PRIVACY.md`, `THIRD_PARTY_LICENSES`), Accent/Theme/Font dialogs.
2. Online lyrics (`LrclibService` using `dart:io` `HttpClient` to `https://lrclib.net/api/get`, `lyrics.db` SQLite cache, 7-day not-found TTL, first-launch prompt, Clear downloaded lyrics).
3. Audio panel (speed, pitch, volume boost, crossfade dual-player, ReplayGain, exclusive audio, 10-band EQ, sleep timer).
4. Tag editor (safe copy-and-swap writes), SMTC / media keys (`smtc_windows`), restore queue/position/volume on launch, file logging.
