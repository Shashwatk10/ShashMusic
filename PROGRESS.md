# Shash Music — Progress

## Status: Milestone 1 (Core) — In Progress

### What Exists
- **Project & Branding**: Flutter Windows project initialized (`pubspec.yaml`, `windows/runner/Runner.rc`, `app_icon.ico`, `LICENSE`, `TERMS.md`, `PRIVACY.md`).
- **Core (`lib/core/`)**: `app.dart`, `constants.dart`, `di.dart`, `motion.dart`, `theme.dart`, plus `lib/main.dart`.
- **Data (`lib/data/`)**: `database.dart` (raw `sqlite3`), `models/` (`album.dart`, `artist.dart`, `playlist.dart`, `track.dart`).
- **Services (`lib/services/`)**: `app_dirs.dart`, `audio_service.dart`, `library_service.dart`, `playback_service.dart`, `queue_service.dart`, `scanner_service.dart`, `settings_service.dart`.
- **UI (`lib/ui/`)**: `shell/` (`app_shell.dart`, `bottom_play_bar.dart`, `title_bar.dart`), `library/` (`albums_view.dart`, `tracks_view.dart`, `placeholder_view.dart`).

### What Is Missing or Broken (to verify)
- `flutter pub get` and `flutter analyze` have not been run yet; `pubspec.yaml` package compatibility (e.g., `media_kit`, `drift` vs raw `sqlite3`, `flutter_taglib`) and cross-file API mismatches between subagent-generated files need verification and fixing.
- Milestone 1 features still to verify/complete: quick audio check, folder picker / open file, scanner end-to-end, database persistence, playback, queue, bottom bar, close-to-quit, and unit/widget tests.

## Milestones
- [ ] **1. Core**: project, window, logo icon, theme, quick audio check, scanner, database, Albums and Tracks, playback, queue, bottom bar. Close quits.
- [ ] **2. Showpiece**: Now Playing, fluid shader, wave seek bar, embedded lyrics, transitions.
- [ ] **3. Library complete**: Artists, Folders, Playlists, detail and genre pages, all clicks in 5A, track menu, search, queue panel.
- [ ] **4. Features**: settings, About, online lyrics, audio panel, equalizer, crossfade, tag editor, media keys, remaining system behavior.
- [ ] **5. Polish**: motion, resizing, every display size, performance, section 13 checks.

## Architecture & Key Decisions
- **Audio**: `media_kit` + `media_kit_libs_windows_audio` (libmpv).
- **Database**: `sqlite3` directly in `%LOCALAPPDATA%\ShashMusic\library.db` (WAL mode, foreign keys).
- **Tags**: `flutter_taglib` (FFI) for reading/writing tags and cover art.
- **State**: `provider` (`ChangeNotifier` for settings, playback, queue; plain providers for library, scanner, audio, database).
- **Window**: `window_manager` with hidden title bar, custom frame, and close-to-quit (`destroy()`).
- **Theme**: Material 3 seeded from `#C2C1FF`, dark background `#141318`, central `Motion` system.

## How to Run
```powershell
flutter pub get
flutter run -d windows
```

## Next Step
Run `flutter pub get` and `flutter analyze`, resolve any dependency or compile errors, and get the app building and opening on Windows.
