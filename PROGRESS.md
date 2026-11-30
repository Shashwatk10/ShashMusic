# Shash Music — Progress

## Status: Milestones 1–5 Complete

## Milestones
- [x] **1. Core**: project, window, logo icon, theme, Win32 file/folder picker, scanner, database, Albums and Tracks (sorting, Play all, Shuffle, playback), queue, bottom bar, close-to-quit, unit tests.
- [x] **2. Showpiece**: Now Playing (`NowPlayingScreen`), rising/Hero transition, `WaveSeekBar`, fluid fragment shader (`shaders/fluid_bg.frag`) + `PaletteService` + gradient/image backgrounds, embedded lyrics parser (`SYLT`/`USLT`/Vorbis/MP4/LRC) + `LyricsView` + `LyricsControlPanel`, fullscreen toggle.
- [x] **3. Library complete**: `ArtistsView`, `FoldersView`, `PlaylistsView` (Liked, History, create, M3U import/export), `AlbumPage`, `ArtistGenrePage`, `QueueDialog`, full `TrackMenu`, `ArtistLinks` & 5A navigation, live TitleBar search.
- [x] **4. Features**: `SettingsScreen`, `AboutPage` (`LICENSE`, `TERMS.md`, `PRIVACY.md`, `THIRD_PARTY_LICENSES`), `LrclibService` online lyrics + `lyrics.db` cache + first-launch prompt, `AudioControlPanel` + dual-player crossfade + ReplayGain + 10-band EQ + sleep timer, `SafeTagWriter` + `TagEditorDialog`, `WindowsSmtcService` media keys, taskbar progress, state save/restore, `AppLogger`, Open-with CLI arg.
- [x] **5. Polish**: fixed `TitleBar` 960×600 overflow, fixed Win32 COM `Finalizer` use-after-free (`0xC0000005`) in `pickFolder`, added `SMTCWindows.initialize()`, moved `ScannerService` to off-UI-thread isolate batches of 32 with immediate cover-art writes and flushed step-by-step logging, responsive layout tests + 1,000-track FLAC stress test, 0 analyzer errors/warnings, 13/13 tests passing, `flutter build windows --release` verified.

## How to Run
```powershell
flutter run -d windows
# or run the built release binary:
.\build\windows\x64\runner\Release\shash_music.exe
```
