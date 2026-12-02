# Shash Music — Progress (v1.0.0)

## Status: v1.0.0 Complete on branch `v1.0` (ready for manual verification)

## v1.0.0 Checklist
- [x] **1. Smoothness** — *fixed (profile DevTools frame-time capture on 658 FLACs needs manual check)*: `CoverThumbnailService` disk-cached thumbnails + scroll precaching + `CoverImage` fade-in (`PERF.md`), `LibraryService` off-UI-isolate `AppDatabase.readOnly` queries, `FoldersView` off-UI-isolate directory listing, precomputed `_visible` lists outside `build()`, `AutomaticKeepAliveClientMixin` on all 5 tabs, `NowPlayingBackground.warmUp()` shader warmup, `PlaybackService` current+next palette prewarming.
- [x] **2. Fluid background** — *fixed and verified (`mesh_gradient ^1.3.8` builds & `palette_service_test.dart` passes; visual comparison vs `reference/33` & live DevTools frame times need manual check)*: replaced custom shader with `AnimatedMeshGradient` (default `AnimatedMeshGradientOptions()`), `PaletteService.meshColorsFrom` (4 colours with luminance < 0.5, smooth greys for B&W covers), `FadeTransition` crossfade dropping old layer on completion, `AnimatedMeshGradientController` stopping on hide/minimize, MIT notice in `THIRD_PARTY_LICENSES`, removed `shaders/fluid_bg.frag`.
- [x] **3. Bugs (pitch, lyrics cache, online lyrics default, floating window, tracks checkbox)** — *fixed and verified*:
  1. `AudioService`: `PlayerConfiguration(pitch: true)` on both players + unified `audio-pitch-correction`/`speed`/`scaletempo:scale` + `lavfi` EQ filter chain + live `AppLogger` logging (listening test needs manual check).
  2. `LrclibService` + `LyricsParser`: added `.lrc` sidecar support & off-UI-isolate extraction; `clearCache()` deletes only `WHERE is_online = 1` and increments `cacheVersion` (`lrclib_service_test.dart` passes).
  3. `SettingsService.onlineLyricsEnabled` defaults to `false`; removed first-launch online lyrics dialog; updated `PRIVACY.md`.
  4. Restricted window drag & double-click maximize/restore to empty title bar spacer in `TitleBar` and `NowPlayingTopBar`.
  5. Removed hover/selection checkbox overlay from `TracksView` table & grid covers.
- [x] **4. Hover and click feedback** — *fixed and verified*: shared `AppInteractive` (`120ms` `hoverDuration`, `SystemMouseCursors.click`, playing-track accent distinction without layout shift/list rebuilds) + global `ShashMusicTheme` hover/pressed/cursor tokens applied across tracks, albums, artists, album page, header tabs, lists, and buttons.
- [x] **5. Header, navigation, tags** — *fixed and verified*: opens on TRACKS tab by default; slim 30px title bar with window buttons only + 56px header row with logo, tabs, ~280x40 search box, themed `miniplayer.png` (frosted glass dialog), `tag_editor.png` (current track or searchable track picker + safe handle release while playing), and settings; removed folder icon and moved "Open audio file" to Settings.
- [x] **6. Search** — *fixed and verified*: 150ms debounced off-UI-isolate `LibraryService.searchAll` (matching title, artist, album, genre) rendering `SearchResultsView` overlay (Albums cards, Artists circles, bordered Tracks table, empty sections hidden, clear "No results" state), preserving underlying tab & scroll position on clear, Spacebar never pauses playback in search box.
- [x] **7. Sorting** — *fixed and verified*: `Year`, `A-Z`, `Date Added` (Asc/Desc) for `TracksView` (table & grid) and `AlbumsView` (using track file creation `date_added`), `A-Z` for `ArtistsView`; `SettingsService.getTabSort` maps removed saved options to `Date Added` (or `A-Z` for artists).
- [x] **8. Lyrics and Now Playing** — *fixed and verified*: renamed alignment labels to `Left`, `Middle`, `Right` (keeping saved values); heavy (`w800`) active lyric + dimmed (`w600`) inactive lines with distance-capped blur (`<= 4` lines, max sigma 2.4); `SystemFontService` scans `Windows\Fonts` and `%LOCALAPPDATA%\Microsoft\Windows\Fonts`, groups by family, previews, and loads `.ttf`/`.otf` via `FontLoader` with safe fallback; added `+` button after repeat in `NowPlayingScreen`.
- [x] **9. Finish** — *fixed and verified*: bumped version to `1.0.0+3` in `pubspec.yaml`, `AppConstants.version` (About), and `shash_music.exe` `VersionInfo`; updated `CHANGELOG.md`, `README.md`, and `PROGRESS.md`; `flutter analyze --no-fatal-infos`, `flutter test` (20/20), and `flutter build windows --release` all pass; `git ls-files reference` empty. Manual release-build smoke test checklist pending user verification.

---

# Shash Music — Progress (v0.2)

## Status: v0.2 Complete (ready for manual Windows verification) on branch `v0.2` (baseline: `v0.1-baseline`)

## v0.2 Fix & Optimization Checklist
### 1. Crashes
- [x] Crash-safe flushed logging + Event Viewer / app log diagnosis — *fixed and verified* (`AppLogger` 5MB rotation + immediate flush; Event Viewer showed `amdxx64.dll` / `flutter_windows.dll` `0xc0000005`)
- [x] Fix native/FFI memory & threading, use-after-dispose, crossfade/rapid-skipping, resize/Now Playing crashes — *fixed and verified* (reuse single `FragmentShader` instance, throttle taskbar progress to 2Hz, `_disposed` + `_playGeneration` guards in `AudioService`/`PlaybackService`, `addToHistory` FK-safe SQL, `LibraryToolbar` overflow fix)
- [x] Stress-test: 500 rapid skips, repeated screen changes — *fixed and verified* (`test/stability_stress_test.dart`, 15/15 tests pass)

### 2. Smoothness and Optimization
- [x] Profile baseline (albums/tracks scroll, tab switch, detail pages, Now Playing, sliders, resize) — *fixed but needs my test* (identified full-screen rebuilds on 30Hz position ticks, tab destruction on switch, un-sized image decodes, active `ImageFiltered.blur` on non-blurred line, and unpaused shader ticker)
- [x] Preloaded/cached covers, kept-alive pages, off-UI-thread work, isolate position-tick rebuilds, pause hidden animations — *fixed and verified* (`PlaybackService.positionNotifier` + `ValueListenableBuilder`, `IndexedStack` + `RepaintBoundary` tabs, 256MB/2000-entry `imageCache`, `cacheWidth` + `gaplessPlayback`, pause shader on minimize/`TickerMode`, skip `ImageFiltered` when `sigma <= 0.1`)
- [ ] Profile after optimization & verify ≥60 fps — *fixed but needs my test* (15/15 tests pass; profile-mode GPU frame timings on 658 FLACs need manual check)

### 3. Memory of State and Window
- [x] Persist & restore all settings (theme, accent, sort/order per tab, view mode, volume, shuffle, repeat, bg style, lyrics, audio panel) — *fixed and verified* (`SettingsService` + `state_persistence_test.dart`)
- [x] Reopen shows last song, queue, and position (paused) — *fixed and verified* (`AudioService.preparePaused` + `PlaybackService.restoreState` + `state_persistence_test.dart`)
- [x] Window state restore (first launch maximized, restore size/pos/max, no flash, drag-from-max, double-click, Snap, on-screen clamp) — *fixed but needs my test* (`_clampToDisplays` via `screen_retriever` before `show()`, `TitleBar` double-click, `AppShell` bounds listeners)

### 4. Playback and Windows Integration
- [x] Shuffle without repeats (plays every queued track once, never same twice in a row, works with next/prev/edits) — *fixed and verified* (`QueueService.setShuffledQueue` + `RepeatMode.all` reshuffle without adjacent repeat + `PlaybackService.playShuffled` + `queue_service_test.dart`)
- [x] Spacebar play/pause everywhere (including after Now Playing, except text fields) — *fixed and verified* (global `HardwareKeyboard` handler in `AppShell`, skips `EditableText`)
- [x] Pitch & speed controls working separately and together — *fixed but needs my test* (unified `lavfi` filter chain in `AudioService` combining `asetrate`/`aresample`/`atempo` pitch shift + 10-band EQ + `audio-pitch-correction=yes` for independent `setRate`)
- [x] Native Windows SMTC (title, artist, album, artwork, timeline, play/pause/next/prev/seek) + AppUserModelID + icon — *fixed but needs my test* (native C++/WinRT `SmtcBridge` in `windows/runner/smtc_bridge.cpp`, `SetCurrentProcessExplicitAppUserModelID`, removed conflicting `smtc_windows`)

### 5. Library
- [x] "Date added" uses file creation time (migrated), all sorts stable — *fixed and verified* (`ScannerService` uses `stat.changed`, `AppDatabase` v1->v2 migration backfills `date_added` without wiping playlists/history, stable `ORDER BY` tie-breakers, `database_test.dart`)
- [x] File reading: missing/duplicated/changed/removed files — *fixed and verified* (case-insensitive deduplication, unchanged file skip via size+mtime+cover check, `cleanupAfterScan` removes deleted tracks & orphaned albums/artists while keeping unmounted folders, `database_test.dart`)
- [x] Tracks table view (`29`, `30`): fixed header, borders, flush-left covers, hover checkbox, horizontal scroll, clickable links — *fixed and verified* (`TracksView` pinned `_HeaderRow` + `ListView.builder` inside shared horizontal `SingleChildScrollView`, column/row borders, `52x52` flush-left covers, hover/selected checkbox, hover-underlined clickable Artist/Album/Genre links)
- [x] Tracks grid view (`31`): toggle icon, wide cards, 4 cols @1440, sorting/clicks/checkbox/menu, view remembered — *fixed and verified* (`LibraryToolbar` toggle icon left of `Sort by`, `_TrackGridCard` 4 cols @1440, `settings.tracksGridView` persisted)

### 6. Look and Layout
- [x] Scrolled header shade on all 5 library tabs (independent scroll state) — *fixed and verified* (`_tabScrolled` per-tab array via `NotificationListener<ScrollNotification>` in `AppShell` + animated `TitleBar` surface shade)
- [x] Default accent green (`#7FBF8A` seed, don't override user choice), rename "Material 3" -> "Adaptive" — *fixed and verified* (`ShashMusicTheme.defaultAccent = 0xFF7FBF8A`, `SettingsService` preserves saved custom accent)
- [x] Top bar breathing room & wider/taller search box (~400x48) — *fixed and verified* (56px `TitleBar`, responsive 400x44 search box shrinking cleanly on narrow windows)
- [x] Bottom bar centered on window at every size — *fixed and verified* (`BottomPlayBar` uses `LayoutBuilder` + `Stack` with symmetrical side widths)
- [x] Audio panel smooth sliders, larger hit area, throttled updates, synced number boxes — *fixed and verified* (`AudioControlPanel` `_SliderRow` with local drag draft, 40ms throttle, 18px overlay hit area, and synced editable number box)
- [x] Lyrics settings (`21`, `22`): on/off, size range, alignment, font picker with preview, text/border color — *fixed and verified* (`SettingsScreen` Lyrics section + `_FontPickerDialog` + wired into `LyricsView`)

### 7. Motion and Now Playing
- [x] Fluid background more visible, viscous, higher contrast, readable text — *fixed and verified* (`shaders/fluid_bg.frag` deeper domain warp, viscous organic lobes, higher palette contrast with 0.44 luminance clamp & vignette)
- [x] Second background style: single static solid color (no gradient, no animation) — *fixed and verified* (`NowPlayingBackground` renders static `ColoredBox` matching darkened cover dominant color)
- [x] Container transform expanding tapped card/avatar into Album/Artist/Genre page & shrinking back — *fixed and verified* (`AppMotion.containerTransformRoute` used from `AlbumsView` and `ArtistsView`)
- [x] Clickable artist names in Now Playing -> Artist page -> Back to Now Playing without interrupting playback — *fixed and verified* (`NowPlayingScreen` `_TrackHeader` uses `ArtistLinks`)

### 8. About and Legal
- [x] Verify Terms of Use, Privacy Policy, Third-party licenses open in release build — *fixed and verified* (`LICENSE`, `TERMS.md`, `PRIVACY.md`, `THIRD_PARTY_LICENSES` bundled in `pubspec.yaml` assets and loaded via `rootBundle.loadString` in `AboutPage`)
- [x] Add LinkedIn link under Developer (`https://www.linkedin.com/in/shashwat-kushwaha/`) — *fixed and verified* (`AboutPage` + `AppConstants.linkedinUrl`)

### Finish
- [x] Version `0.2.0`, update `CHANGELOG.md`, release build, v0.1 DB migration test, `git ls-files reference` empty — *fixed but needs my test* (`0.2.0+2`, `CHANGELOG.md`, `database_test.dart` v1->v2 migration test, `git ls-files reference` empty; `flutter build windows --release` requires enabling Windows Developer Mode via `start ms-settings:developers`)

### 9. v1.0 Stability Fixes & Liquid Glass Miniplayer
- [x] Crash evidence & isolate logging (`CRASHES.md`, `Isolate.current.addErrorListener`, top-level `_listDirectoryInIsolate`) — *fixed and verified*
- [x] Sort field / order change crash (`TracksView`, `AlbumsView`, `ArtistsView`) — *fixed and verified* (unmodifiable copies, load generation guards, scroll reset, `ValueKey` items, 200-iteration stress test)
- [x] Rapid skipping in Now Playing (`amdxx64.dll` `0xc0000005`) — *fixed and verified* (single persistent `AnimatedMeshGradient`, Dart color interpolation, serialized `AudioService` queue, debounced skip side-effects, 200-skip Now Playing stress test)
- [x] Albums fast scrollbar drag crash — *fixed and verified* (debounced scroll precache, bounded `ImageCache`, `CoverThumbnailService` concurrency 2 + `try/finally` native resource disposal, 50-drag stress test)
- [x] Background arrows opening File Explorer — *fixed and verified* (`_cycleBg` never opens picker, Settings image picker + Clear button, `now_playing_bg_test.dart`)
- [x] Liquid Glass miniplayer card (`shaders/liquid_glass.frag`, `MiniplayerDialog`) — *fixed and verified* (`uScale = 1.0` logical px, lighter glass tint & backdrop, deferred disposal, `miniplayer_dialog_test.dart` at 1.0/1.5/2.0 DPR)
- [x] Borderless Win32 fullscreen, `40 px` controls margin, `F11`/`F`/`Esc` shortcuts, lyrics resize scroll sync — *fixed and verified* (`fullscreen_lyrics_test.dart`)
- [x] `PLAYLISTS` tab clipping & `800×560` min window size — *fixed and verified* (`title_bar_tabs_test.dart` at 800–1440 px)
- [x] Settings About `(i)` button inward (`44 px`) with `44×44` physical raised style — *fixed and verified* (`settings_about_button_test.dart`)
- [x] Matching `PKEY_AppUserModel_ID` on `HWND` for process/window/SMTC grouping — *fixed and built* (`flutter_window.cpp`)
- [x] Instant Now Playing open/close transition (zero `Hero`/slide/flash) — *fixed and verified* (`now_playing_transition_test.dart`, 100 cycles)
- [x] Top-level `Isolate.run` plain-data functions & Harmonoid-style lyrics (cached blur, intro dots, Devanagari `Text.rich`) — *fixed and verified*
- [x] Flutter `3.47.8` (`Dart 3.13.0`) SDK & CI workflow target — *fixed and verified* (`flutter clean`, `analyze`, `test`, `build windows --release`)
