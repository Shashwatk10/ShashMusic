# Shash Music — Crash Evidence & Root Cause Log (`v1.0`)

## 1. Verified Evidence (Directly Observed)

### Windows Event Viewer (Application Log)
- **`shash_music.exe` v1.0.0.3** (`12/1/2026 12:20:20`, `12/1/2026 12:27:16`, `12/1/2026 12:29:22`, `12/1/2026 12:30:57`):
  - **Faulting module:** `amdxx64.dll` (version `32.0.32029.2010`, AMD Radeon 780M driver)
  - **Exception code:** `0xc0000005` (Access Violation)
  - **Fault offsets:** `0x00000000004f4bb6`, `0x0000000000327056`
- **`shash_music.exe` v0.2.0.2** (`12/1/2026 11:25:46`, `12/1/2026 11:26:00`):
  - **Faulting module:** `flutter_windows.dll`
  - **Exception codes:** `0xc0000005`, `0xc000041d`, `0xc0000409`

### Application Log (`%LOCALAPPDATA%\ShashMusic\shash_music.log`)
- **Isolate closure capture** (`12:17:12`, `12:27:03`, `16:05:19`, `16:32:24`):
  - `Unhandled platform error | Invalid argument(s): Illegal argument in isolate message: object is unsendable - Library:'dart:async' Class: _AsyncCompleter@5048458`
  - Retaining path in log: `WidgetsFlutterBinding` -> `PipelineOwner` -> `InheritedElement` -> `SingleChildStatelessElement` (`package:nested` / `MultiProvider`) / `_AnimatedState` / `RenderCustomPaint`.
- **Rapid skipping** (`12:43:38`–`12:43:42`): Multiple `audio:` commands ~200 ms apart before an `amdxx64.dll` `0xc0000005` crash.
- **Background arrows** (`12:43:22`–`12:43:29`): Background arrow invoked `pickAudioFile: invoking native channel`.

### Flutter SDK & Upstream Issue Check
- Local SDK: `Flutter 3.50.1` (`ae9b586f34`, released `2026-11-20`).
- Upstream issue **`flutter/flutter#196618`** (*"[Windows] 3.50 crashes within seconds when images are decoded while frames present: eglSwapBuffers no longer excludes the IO context's GL calls on ANGLE's D3D11 device"*).
- Mitigation **`flutter/flutter#196991`** (*"[CP-stable] Windows: Enable D3D11 multithread protection on ANGLE's device"*) was merged on `2026-11-24T18:41:20Z` to `flutter-3.50-candidate.0`, which is **after** `3.50.1` (`2026-11-20`), and no `3.50.2` stable release is published yet.

---

## 2. Assumed / Hypothesized Causes (Until Verified After SDK Change & Stress Test)
- **GPU driver crash (`amdxx64.dll` / `flutter_windows.dll` `0xc0000005`):**
  - *Primary hypothesis:* Upstream Flutter 3.50 D3D11/ANGLE multithread race (`flutter/flutter#196618`) when IO thread decodes album covers while the raster thread presents frames (`AnimatedMeshGradient` / scrolling grids).
  - *Contributing app-side factors (fixed):* Recreating `AnimatedMeshGradient` with changing `ValueKey`s on skip, unbounded `precacheImage` storms during fast scrollbar drags, and unserialized `AudioService` commands.
- **What silently failed from `"Illegal argument in isolate message: object is unsendable"`:**
  - *Cause:* Calling `Isolate.run(() { ... })` inside `async` instance methods (`ScannerService._collectAudioFiles`, `LibraryService._read`, `LrclibService.resolveLyrics`, `FoldersView._loadDirectory`) allowed Dart closures to capture `_AsyncCompleter` and `this` (`ChangeNotifier` listeners / `State` / `MultiProvider` / `WidgetsFlutterBinding`).
  - *Silent failures:* Folder listing in `FoldersView`, background audio file collection in `ScannerService`, or embedded lyrics extraction in `LrclibService` threw `ArgumentError` on isolate send and aborted without completing.

---

## 3. Fixes Applied
1. **Isolate calls (Part B):** All `Isolate.run` calls across `FoldersView`, `ScannerService`, `LibraryService`, `SystemFontService`, and `LrclibService` now invoke top-level functions with plain data arguments only.
2. **App-side stability fixes:**
   - Unmodifiable sorted snapshots, `_loadGen` guards, `ValueKey` items, and scroll reset on sort/order changes.
   - Single persistent `AnimatedMeshGradient` with Dart `Color.lerp`, serialized `AudioService` queue, and debounced skip side-effects.
   - Debounced scroll precaching, `CoverThumbnailService` concurrency 2 with `try/finally` native resource disposal, and bounded `imageCache`.
   - `_cycleBg` never opens File Explorer; background image picker moved to Settings.
3. **Windows Error Reporting local dumps:** Not enabled (requires user permission).
