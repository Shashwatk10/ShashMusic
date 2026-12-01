# Shash Music v1.0.0 — Performance & Smoothness Report

## Target Display & Frame Budget
- **Display:** 2880 × 1800 @ **120 Hz** (AMD Radeon 780M + NVIDIA GeForce RTX 4060 Laptop GPU)
- **Frame budget:** **8.33 ms** per frame (UI + Raster)

## Audited Bottlenecks (Before)
1. **UI-isolate SQLite queries (`LibraryService`):** `getAllTracks`, `getAllAlbums`, `getAllArtists`, and search ran synchronously on the UI isolate via `Future.value(_db....)`.
2. **Sorting/filtering inside `build()`:** `AlbumsView`, `TracksView`, and `ArtistsView` re-filtered and re-sorted the full list inside `build()` on every `setState` or scan progress tick.
3. **Synchronous directory I/O in `FoldersView.build()`:** `Directory.existsSync()`, `dir.listSync()`, and sorting ran on the UI thread during every build.
4. **Full-resolution cover art reads:** Grids and lists decoded raw embedded cover JPEGs from disk on first display without disk-cached thumbnails or scroll precaching.
5. **Now Playing first-open shader compilation & palette extraction:** `ui.FragmentProgram.fromAsset` and `PaletteService.extractPalette` were triggered on demand when opening Now Playing or changing tracks.

## Optimizations Applied (After)
1. **Off-UI-isolate SQLite reads:** `LibraryService` now executes read-only queries in `Isolate.run` using `AppDatabase.readOnly(dbPath)`.
2. **Precomputed visible lists + `AutomaticKeepAliveClientMixin`:** `AlbumsView`, `TracksView`, `ArtistsView`, `FoldersView`, and `PlaylistsView` preserve scroll state via `IndexedStack` + `AutomaticKeepAliveClientMixin`, and `_visible` lists are precomputed only on data/sort/search changes.
3. **Off-UI-isolate folder listing:** `FoldersView` lists and sorts directories/files in `Isolate.run`.
4. **Disk thumbnail cache + scroll precache + fade-in:** `CoverThumbnailService` generates downscaled PNG thumbnails (`<coversDir>/thumbs/`) at 200% DPI `cacheWidth` with bounded concurrency, `CoverImage` uses `ResizeImage` + `AnimatedOpacity` (zero layout shift) + `RepaintBoundary`, and `AlbumsView` / `TracksView` precache ~12–14 items ahead of scroll.
5. **Fluid mesh background (`mesh_gradient ^1.3.8`):** `NowPlayingBackground` uses `AnimatedMeshGradient` with default `AnimatedMeshGradientOptions()`, an `AnimatedMeshGradientController` that stops the ticker when minimized/hidden/animations-off, `FadeTransition` song crossfades that drop the old layer on completion, and `PaletteService.meshColorsFrom` ensuring 4 dark colours (`luminance < 0.5`) and smooth greys for B&W covers.
6. **Isolated 30 Hz position updates & paused hidden animations:** `ValueNotifier<Duration>` rebuilds only `WaveSeekBar` and `LyricsView`; `NowPlayingBackground` stops its controller when minimized or hidden.

## Verification
- `flutter analyze --no-fatal-infos`: 0 errors, 0 warnings.
- `flutter test`: all 22 unit/widget/stress tests passing (including `palette_service_test.dart`, 1,000-track scan & 500-skip stability stress tests).
- `flutter build windows --release`: clean release build verified (`AnimatedMeshGradient` compiles cleanly on Flutter 3.50.1).
- *Manual `flutter run --profile` DevTools frame-time capture on the 658-FLAC library and visual comparison against `reference/33-harmonoid-now-playing-lyrics.png` are noted for user verification on target hardware.*
