# Changelog

## [1.0.0] - 2026-12-02
The first stable release.

### New
- Search results grouped into albums, artists and tracks
- Sorting by Date Added, Year or A-Z
- Installed-font picker for lyrics and a refreshed lyric style
- New fluid Now Playing background (`mesh_gradient`)
- Tag editor button in the header
- Miniplayer preview card (the miniplayer itself comes later)
- Hover and press feedback across the app
- Opens on the Tracks tab

### Changed
- Online lyrics (`lrclib.net`) are off by default
- Now Playing opens and closes instantly

### Fixed
- Crashes while scrolling, sorting and skipping songs quickly
- Pitch control (`PlayerConfiguration(pitch: true)`)
- Embedded lyrics disappearing after clearing the online lyrics cache
- Fullscreen and window layout problems

If you use 0.1.0 or 0.2.0, please upgrade.

## [0.2.0] - 2026-12-01
### Added
- Native C++/WinRT Windows SMTC integration (`SmtcBridge`) with `AppUserModelID` and artwork/timeline/transport controls.
- Full Tracks table view (fixed header, column/row borders, flush-left covers, hover checkboxes, horizontal scroll, clickable links) and persistent Tracks grid view.
- Scrolled header shade per library tab with independent scroll state.
- Full Lyrics settings: enable/disable, size range (`RangeSlider` 12–128), alignment, searchable system font picker with preview, text color, and border color.
- Container-transform page transitions for Album and Artist detail pages, and clickable artist links on Now Playing.
- LinkedIn developer link in About page.

### Fixed & Optimized
- Fixed GPU/shader disposal, rapid-skipping/crossfade race conditions, FK history crash, narrow toolbar overflow, and taskbar progress cleanup.
- Isolated 30 Hz position ticks (`ValueNotifier`), kept library tabs alive (`IndexedStack`), added image cache sizing, and paused hidden shader animations.
- Restored all user preferences, last track/queue/position (paused), and clamped window bounds on launch; added title-bar double-click maximize/restore.
- Shuffle queue now plays every track once without adjacent repeats; global Spacebar play/pause; unified `lavfi` pitch + EQ filter chain.
- Backfilled `date_added` from file creation time on v0.1->v0.2 upgrade without wiping library/playlists, and pruned deleted tracks on rescan.
- Updated default accent to sage green (`#7FBF8A`), centered bottom bar controls on window, and smoothed audio panel sliders with synced number boxes.

### Known Issues / Pending Manual Verification
- GPU frame-time profiling (`≥60 fps` on 658+ FLAC libraries), Windows SMTC hardware media key testing, combined Pitch + 10-band EQ `lavfi` listening check, and multi-monitor window-restore edge cases are pending manual verification on target hardware.
- Unsigned Windows builds may trigger SmartScreen (*"Windows protected your PC"*).

## [0.1.0] - 2026-11-30 (Initial Beta)
### Added
- Core Windows desktop shell with custom title bar, Material 3 dynamic accent theming, and close-to-quit.
- Isolate-batched library scanner (`flutter_taglib`) and SQLite library database (`library.db`).
- Albums, Tracks, Artists, Folders, and Playlists (*Liked songs*, *History*, M3U import/export) views, plus Album/Artist/Genre detail pages.
- Now Playing screen with GLSL fluid shader background, gradient/image modes, shared `WaveSeekBar`, and fullscreen mode.
- Embedded lyrics parser (ID3 `SYLT`/`USLT`, FLAC/Vorbis, MP4, LRC) and optional offline-cached LRCLIB lookup (`lyrics.db`).
- Audio control panel (speed, pitch, volume boost, crossfade, ReplayGain, exclusive audio, 10-band EQ, sleep timer).
- Safe copy-and-swap tag editor, native Win32 file/folder picker, Recycle Bin delete, and Settings/About pages.
