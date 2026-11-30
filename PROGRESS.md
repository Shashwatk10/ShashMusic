# Shash Music — Progress

## Status: Milestone 2 (Showpiece) — Starting

## Milestones
- [x] **1. Core**: project, window, logo icon, theme, Win32 file/folder picker, scanner, database, Albums and Tracks (sorting, Play all, Shuffle, playback), queue, bottom bar, close-to-quit, unit tests.
- [ ] **2. Showpiece**: Now Playing, fluid shader, wave seek bar, embedded lyrics, transitions.
- [ ] **3. Library complete**: Artists, Folders, Playlists, detail and genre pages, all clicks in 5A, track menu, search, queue panel.
- [ ] **4. Features**: settings, About, online lyrics, audio panel, equalizer, crossfade, tag editor, media keys, remaining system behavior.
- [ ] **5. Polish**: motion, resizing, every display size, performance, section 13 checks.

## Architecture & Key Decisions
- **Audio**: `media_kit ^1.2.6` + `media_kit_libs_windows_audio` (libmpv).
- **Database**: `sqlite3` directly in `%LOCALAPPDATA%\ShashMusic\library.db` (WAL mode, foreign keys).
- **Tags**: `flutter_taglib ^1.6.0` (`TagLibFile.open`) for reading/writing tags and cover art.
- **Platform**: `PlatformBridge` (`lib/platform/win32_platform_bridge.dart`) for Win32 file/folder dialogs, Recycle Bin, and Explorer reveal.
- **State**: `provider` (`ChangeNotifier` for settings, playback, queue, scanner; plain providers for library, audio, database).
- **Window**: `window_manager ^0.5.2` with hidden title bar, custom frame, and close-to-quit (`destroy()`).
- **Theme**: Material 3 seeded from `#C2C1FF`, dark background `#141318`, central `Motion` system.

## How to Run
```powershell
flutter pub get
flutter run -d windows
```

## Next Step
Milestone 2:
1. Shared `WaveSeekBar` widget (animated sine wave while playing, flat when paused, straight remainder).
2. Color palette extraction from album art (pure Dart isolate) + Fluid fragment shader (`shaders/fluid_bg.frag`) + Calm gradient & user image backgrounds with ~800 ms cross-fade.
3. Embedded lyrics parser (ID3 SYLT/USLT, Vorbis/FLAC, MP4, LRC timestamps, UTF-8/UTF-16) + timed/plain lyrics display + per-track lyrics control popup.
4. `NowPlayingScreen` with Hero/rising transition from `BottomPlayBar` and fullscreen toggle.
