# Shash Music — Progress

## Status: Milestone 5 (Polish & Section 13 Checks) — Starting

## Milestones
- [x] **1. Core**: project, window, logo icon, theme, Win32 file/folder picker, scanner, database, Albums and Tracks (sorting, Play all, Shuffle, playback), queue, bottom bar, close-to-quit, unit tests.
- [x] **2. Showpiece**: Now Playing (`NowPlayingScreen`), rising/Hero transition, `WaveSeekBar`, fluid fragment shader (`shaders/fluid_bg.frag`) + `PaletteService` + gradient/image backgrounds, embedded lyrics parser (`SYLT`/`USLT`/Vorbis/MP4/LRC) + `LyricsView` + `LyricsControlPanel`, fullscreen toggle.
- [x] **3. Library complete**: `ArtistsView`, `FoldersView`, `PlaylistsView` (Liked, History, create, M3U import/export), `AlbumPage`, `ArtistGenrePage`, `QueueDialog`, full `TrackMenu`, `ArtistLinks` & 5A navigation, live TitleBar search.
- [x] **4. Features**: `SettingsScreen`, `AboutPage` (`LICENSE`, `TERMS.md`, `PRIVACY.md`, `THIRD_PARTY_LICENSES`), `LrclibService` online lyrics + `lyrics.db` cache + first-launch prompt, `AudioControlPanel` + dual-player crossfade + ReplayGain + 10-band EQ + sleep timer, `SafeTagWriter` + `TagEditorDialog`, `WindowsSmtcService` media keys, taskbar progress, state save/restore, `AppLogger`, Open-with CLI arg.
- [ ] **5. Polish**: motion, resizing, every display size, performance, section 13 checks (widget tests at 960x600, 1366x768, 1440x900, 3840x2160; release build).

## How to Run
```powershell
flutter pub get
flutter run -d windows
```

## Next Step
Milestone 5:
1. Responsive layout widget tests across 960x600, 1366x768, 1440x900, and 3840x2160 with long titles, many artists, missing tags, and empty library (verifying zero overflow/layout exceptions).
2. `flutter analyze`, `flutter test`, and `flutter build windows --release` verification.
