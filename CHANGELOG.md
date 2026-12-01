# Changelog

## [1.0.0] - 2026-12-01
### Added
- Unified debounced (150 ms) off-UI-isolate Search overlay showing Albums, Artists, and bordered Tracks sections over the active tab without losing scroll position.
- Slim 30 px title bar (window controls + empty-space drag/double-click only) and 56 px header row opening on TRACKS by default, with `280×40` search bar, Miniplayer frosted-glass notice dialog, Tag Editor button (current track or searchable track picker), and Settings.
- Dynamic `SystemFontService` (`FontLoader`) discovering both system-wide and per-user (`%LOCALAPPDATA%\Microsoft\Windows\Fonts`) fonts with family grouping, live preview, and safe fallback.
- `+` (Add to playlist) button in Now Playing controls after Repeat, and "Open audio file" moved to Settings.
- Shared 120 ms hover/press/pointer-cursor feedback (`AppInteractive` + theme tokens) with distinct playing-track highlight and zero layout shift.

### Fixed & Optimized
- Replaced the Now Playing fluid background with `mesh_gradient` (`AnimatedMeshGradient`), custom 4-colour dark/monochrome palette mapping (`luminance < 0.5`), smooth crossfades dropping old layers, and automatic pause when hidden or minimized.
- Added disk-cached cover thumbnails (`CoverThumbnailService`), scroll-ahead precaching, `CoverImage` fade-in without layout shift, off-UI-isolate SQLite reads (`AppDatabase.readOnly`), off-UI-isolate folder listing, precomputed sorted/filtered lists, and `AutomaticKeepAliveClientMixin` across all 5 tabs (`PERF.md`).
- Fixed pitch control via `PlayerConfiguration(pitch: true)` on both main and crossfade players with unified `audio-pitch-correction`/`speed`/`scaletempo:scale` + `lavfi` EQ filter chain.
- Fixed "Clear downloaded lyrics" to delete only `is_online = 1` entries; added `.lrc` sidecar support and off-UI-isolate extraction so embedded/local lyrics survive without rescanning.
- Set online lyrics (`lrclib.net`) to **off by default** and removed the first-launch prompt.
- Restricted window drag and double-click maximize/restore strictly to empty title bar space; removed hover checkbox from Tracks covers.
- Standardized sorting to `Year`, `A-Z`, and `Date Added` (Asc/Desc) for Tracks and Albums, and `A-Z` for Artists; mapped removed saved options to `Date Added`.
- Renamed lyrics alignment options to `Left`, `Middle`, `Right` (keeping saved values working), made active lyric heavy (`w800`), and capped nearby blur distance (`<= 4` lines).
- Safe copy-modify-swap tag writing now temporarily releases/reopens the player handle when editing the currently playing file.
- Implemented the Liquid Glass miniplayer overlay (`shaders/liquid_glass.frag`) with logical-pixel shader coordinates (`uScale = 1.0`), snapshot backdrop, spring entrance, and automatic pause/cleanup.
- Fixed borderless Win32 fullscreen (`setBorderlessFullscreen`) to restore prior floating bounds or maximized state, added `F11`/`F` shortcuts, `40 px` bottom margin, and lyrics scroll preservation on resize.
- Prevented `PLAYLISTS` tab clipping by shrinking/collapsing the search bar first (`800×560` minimum window size).
- Moved the Settings About `(i)` button inward (`44 px` from right edge) with a `44×44` raised physical style.
- Matched `PKEY_AppUserModel_ID` on the Win32 `HWND` to the process/SMTC `AppUserModelID`.
- Made Now Playing open/close transitions instant (`Duration.zero`, no `Hero`/slide/fade) with synchronous cached palette initialization.
- Matched Harmonoid lyrics styling (pure white `~1.8×` active line, cached blur on inactive lines, shrinking intro dots, and seam-free Devanagari `Text.rich` shaping).
- Moved all `Isolate.run` calls to top-level plain-data functions and targeted Flutter `3.47.8` (`Dart 3.13.0`) to avoid the Windows 3.50 D3D11/ANGLE race.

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
