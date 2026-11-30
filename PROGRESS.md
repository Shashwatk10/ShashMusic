# Shash Music — Progress

## Status: Milestone 3 (Library complete) — Starting

## Milestones
- [x] **1. Core**: project, window, logo icon, theme, Win32 file/folder picker, scanner, database, Albums and Tracks (sorting, Play all, Shuffle, playback), queue, bottom bar, close-to-quit, unit tests.
- [x] **2. Showpiece**: Now Playing (`NowPlayingScreen`), rising/Hero transition, `WaveSeekBar`, fluid fragment shader (`shaders/fluid_bg.frag`) + `PaletteService` + gradient/image backgrounds, embedded lyrics parser (`SYLT`/`USLT`/Vorbis/MP4/LRC) + `LyricsView` + `LyricsControlPanel`, fullscreen toggle.
- [ ] **3. Library complete**: Artists, Folders, Playlists, detail and genre pages, all clicks in 5A, track menu, search, queue panel.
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
Milestone 3:
1. Queue panel (`QueueDialog`) wired from `BottomPlayBar` and `NowPlayingScreen` (`+` add to playlist & queue button).
2. Full Track Menu (Play next, Add to now playing, Add to playlist, Show album, Show artist, Show in file manager, File information, Refresh, Delete to Recycle Bin) + shared click/link helper for 5A (Artist, Album, Genre links, selection checkboxes).
3. Artists tab, Artist/Genre detail page, Album detail page (`07-album-page.png`), Folders tab, Playlists tab (Liked, History, create/edit/M3U import/export), and TitleBar search filtering.
