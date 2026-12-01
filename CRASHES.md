# Shash Music — Crash Evidence & Root Cause Log (`v1.0`)

## Collected Evidence

### 1. Windows Event Viewer (Application Log)
- **`shash_music.exe` v1.0.0.3** (`12/1/2026 12:20:20`, `12:27:16`, `12:29:22`, `12:30:57`):
  - **Faulting module:** `amdxx64.dll` (version `32.0.32029.2010`, AMD Radeon 780M driver)
  - **Exception code:** `0xc0000005` (Access Violation)
  - **Fault offsets:** `0x00000000004f4bb6`, `0x0000000000327056`
- **`shash_music.exe` v0.2.0.2** (`12/1/2026 11:25:46`, `11:26:00`):
  - **Faulting module:** `flutter_windows.dll`
  - **Exception codes:** `0xc0000005`, `0xc000041d`, `0xc0000409`

### 2. Application Log (`%LOCALAPPDATA%\ShashMusic\shash_music.log`)
- **Isolate closure capture:** `Unhandled platform error | Invalid argument(s): Illegal argument in isolate message: object is unsendable - Library:'dart:async' Class: _AsyncCompleter` with retaining path through `WidgetsFlutterBinding` / `RenderCustomPaint` / `AnimationController`.
- **Rapid skipping in Now Playing (`12:43:38`–`12:43:42`):** Multiple overlapping `audio:` commands ~200 ms apart followed by `amdxx64.dll` `0xc0000005` crash.
- **Background arrows (`12:43:22`–`12:43:29`):** Pressing the background arrow invoked `pickAudioFile: invoking native channel` instead of switching backgrounds.

## Root Causes & Fixes
1. **Sort field / order change crash:** Sorting mutated lists or allowed stale async loads/scroll offsets to race with `ListView`/`GridView` rebuilds. Fixed by sorting a fresh copy, publishing `List.unmodifiable`, discarding stale async loads via generation counters, resetting scroll offset to `0`, and keying items.
2. **Rapid skipping in Now Playing (`amdxx64.dll` `0xc0000005`):** `NowPlayingBackground` recreated `AnimatedMeshGradient` with a new `ValueKey` on every song change, rapidly allocating/disposing `FragmentShader` resources on the AMD GPU driver while `AudioService` ran overlapping `open`/`stop`/`af` calls. Fixed by keeping a single persistent `AnimatedMeshGradient` and interpolating its 4 colours in Dart, serializing all `AudioService` commands with latest-wins generation checks, and debouncing heavy palette/lyric/SMTC work (~150 ms) after skipping settles.
3. **Albums scrollbar fast-drag crash:** Unbounded `precacheImage` calls and concurrent `ui.instantiateImageCodec` decodes flooded GPU/IO memory during rapid scrollbar dragging. Fixed by debouncing scroll precache (max 4 items after scroll settles), capping `CoverThumbnailService` concurrency to 2 with guaranteed `try/finally` disposal of `ui.Codec` and `ui.FrameInfo`, and bounding `imageCache` (`500` items / `128 MB`).
4. **Background arrows opening File Explorer:** `NowPlayingScreen._cycleBg` called `PlatformBridge.instance.pickAudioFile()` when cycling onto `NowPlayingBgMode.image` with `_userBgImage == null`. Fixed by removing all file picking from `_cycleBg`, skipping `image` unless a valid image is already configured in Settings, and adding a dedicated background image picker/clear control in Settings.
5. **Note on Windows Error Reporting local dumps:** Not enabled (requires user permission).
