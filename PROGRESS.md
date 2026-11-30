# Shash Music — Progress

## Status: Milestone 1 (Core) — Building & Opening

### Done
- Project initialized with GPL-3.0-only headers, `app_icon.ico`, `Runner.rc` branding.
- `flutter pub get` resolved (`media_kit ^1.2.6`, `flutter_taglib ^1.6.0`, `window_manager ^0.5.2`, `sqlite3 ^2.7.4`, `smtc_windows ^1.1.0`, `provider ^6.1.4`).
- Fixed all cross-file API mismatches (`theme.dart`, `audio_service.dart`, `library_service.dart`, `scanner_service.dart`, `playback_service.dart`, `database.dart`, `bottom_play_bar.dart`, `albums_view.dart`, `tracks_view.dart`).
- `flutter analyze` has 0 errors and 0 warnings.
- `flutter test` passes; `flutter build windows --debug` builds `shash_music.exe` and opens cleanly.

## Milestones
- [ ] **1. Core**: project, window, logo icon, theme, quick audio check, scanner, database, Albums and Tracks, playback, queue, bottom bar. Close quits.
- [ ] **2. Showpiece**: Now Playing, fluid shader, wave seek bar, embedded lyrics, transitions.
- [ ] **3. Library complete**: Artists, Folders, Playlists, detail and genre pages, all clicks in 5A, track menu, search, queue panel.
- [ ] **4. Features**: settings, About, online lyrics, audio panel, equalizer, crossfade, tag editor, media keys, remaining system behavior.
- [ ] **5. Polish**: motion, resizing, every display size, performance, section 13 checks.

## Architecture & Key Decisions
- **Audio**: `media_kit ^1.2.6` + `media_kit_libs_windows_audio` (libmpv).
- **Database**: `sqlite3` directly in `%LOCALAPPDATA%\ShashMusic\library.db` (WAL mode, foreign keys).
- **Tags**: `flutter_taglib ^1.6.0` (`TagLibFile.open`) for reading/writing tags and cover art.
- **State**: `provider` (`ChangeNotifier` for settings, playback, queue; plain providers for library, scanner, audio, database).
- **Window**: `window_manager ^0.5.2` with hidden title bar, custom frame, and close-to-quit (`destroy()`).
- **Theme**: Material 3 seeded from `#C2C1FF`, dark background `#141318`, central `Motion` system.

## How to Run
```powershell
flutter pub get
flutter run -d windows
```

## Next Step
Complete Milestone 1 remaining features one at a time:
1. Verify/wire Open File & Add Folder picker (`file_picker` or Win32 `IFileOpenDialog` via `win32`) + rescan refresh & progress indicator.
2. Wire Playback from Albums/Tracks views (Play all, Shuffle, Sort/Order, row tap to play, close-to-quit test, unit tests for scanner/database/queue).
