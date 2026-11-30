# Shash Music: build prompt

You are a senior Flutter and Windows engineer. Build **Shash Music**, a local-first, offline-capable music player for Windows 10/11 x64, created by Shashwat Kushwaha. It must feel smooth and polished and be publishable as a free open-source project. Deliver real, working code: no placeholders and no pseudo-code.

## 0. How to work (autonomous, limited budget)
My model quota is small and may run out at any moment. A different model may continue your work.
- **Do not wait for approval and do not stop between milestones.** Make sensible decisions, note them in PROGRESS.md, and keep going. Stop only if blocked on something only I can provide, or before anything destructive or outside this project folder.
- First, briefly: read this file, run `git init`, write PROGRESS.md (milestone checklist, architecture, key decisions, package versions, how to run, next step).
- Keep PROGRESS.md short and current. Update it and commit after every working feature, not only at milestone ends. Never leave the main branch unable to build.
- **Handover:** if PROGRESS.md exists, read it, check `git log` and `git status`, run the build, and continue from "next step". Do not rewrite or restyle working code.
- Save tokens: open each `reference/` image only when building that screen (file names say which is which). No long explanations, no reprinting files, edit only what is needed, trim long command output.
- Run `flutter analyze` and `flutter test` yourself and fix failures. If one problem resists three attempts, record it, hide the unfinished feature and move on.
- Never claim something works unless you ran or observed it.
- Verify that each package exists, is maintained and has a compatible license. Pin versions.
- Never delete or modify my music files. Test tag writing and delete only on generated or copied files.

Where this text and a screenshot disagree, **this text wins**. Ignore any macOS menu bar. Do not reproduce album art, names or removed features (Login, Plus, Material Design 2, translation, LRC lookup, download button). If `reference/` is empty, stop and ask.

## 1. Priorities
1. Reliable playback and no data loss.
2. Smoothness: 60 fps or the display's refresh rate, no jank while scrolling, resizing or changing screens.
3. Visual match with the references.
4. All features below.

Normal memory use for a Flutter player is fine. Avoid leaks and unbounded caches.

## 2. Identity, legal, offline
- Name: Shash Music. Author: Shashwat Kushwaha, https://github.com/Shashwatk10
- License: **GPL-3.0-only**, "Copyright (C) 2026 Shashwat Kushwaha". Keep the provided `LICENSE` file (official GPLv3 text) unchanged. Add `SPDX-License-Identifier: GPL-3.0-only` headers to source files.
- Use the provided `TERMS.md` and `PRIVACY.md`, show them in the app, and tell me if the finished app contradicts them. Nothing may restrict the rights the GPL grants.
- Put the author in README, About, pubspec.yaml, exe file properties and installer publisher.
- Logo (ready): `assets/branding/logo.png` (1024x1024, transparent corners) and `app_icon.ico` (16 to 256 px). Use them for the exe (replace the default Flutter icon), taskbar, installer, About and README. Do not redraw or recolor them.
- Own app icon and wording. Do not copy any other player's code, binaries, assets, logo or name, and do not mention it in the app or repository.
- `reference/` goes in `.gitignore` and is never shipped.
- Open-licensed fonts and icons only. Do not bundle proprietary fonts; users may select installed ones.
- Completely free: no paid tier, "Plus" section, locked features, login or ads.
- Network: the app must be fully usable offline. The **only** request the app itself may make is the optional lyrics lookup to `https://lrclib.net` (section 7). No updater, telemetry, online artwork, translation, scrobbling, Discord or URL playback. Use Dart's built-in HTTP client, no analytics or other networking packages, and restrict the player to local files. A GitHub link the user clicks opens in their default browser.
- Include THIRD_PARTY_LICENSES. Check the licenses of the bundled libmpv and tag library and meet their terms.

## 3. Stack
- Flutter and Dart, Material 3 only.
- `media_kit` with libmpv for audio.
- SQLite for the library.
- A tag library that can read and write tags, artwork and embedded lyrics (for example TagLib through FFI).
- Windows media controls (SMTC), media keys, taskbar progress, custom window frame.
- Folder-based app like a normal Flutter release: exe, DLLs and `data` folder.
- Keep Windows-specific code behind interfaces so macOS can be added later. Build Windows only now.
- App data in `%LOCALAPPDATA%\ShashMusic`: configuration, library, playlists and lyrics databases, plus Covers, ArtistImages and Backgrounds folders.
- Scan and process images off the UI thread. Virtualize every long list and grid.

## 4. Look (all screens)
- Default accent `#C2C1FF`, dark background about `#141318`, bars and cards slightly raised. Derive every surface from the accent with Flutter's Material 3 color scheme.
- Approximate logical sizes for a 1440 x 900 window: bottom bar 96, table row 52, album cover 150, grid gap 16, Now Playing cover 250. Compare side by side with the references and adjust.
- Responsive on every display: test 100, 125, 150 and 200% scaling, 1366x768 to 4K, and moving between monitors. My screen is 2880x1800 at 200%. Set a minimum window size. Nothing may overlap or clip.
- Animation duration comes from settings (default 300 ms). Tooltips on icon buttons.

## 4A. Motion and polish
Aim for the finish of a top-tier native app: calm, quick, consistent. Judge every screen by that.
- One central motion system (durations, curves, springs) used everywhere, scaled by the animation speed setting. No ad hoc values.
- Page changes (artist, album, genre, settings, About): shared-element transition for the cover or avatar, with a fade-through for the rest. Back reverses it. Switching library tabs cross-fades smoothly.
- Opening Now Playing: it rises from the bottom bar and the cover grows into place; closing reverses.
- Dialogs, menus and panels fade and scale from their origin. Hover, press, toggle, play/pause icon, queue reorder and list removal are all animated.
- Animations can be interrupted and reversed without jumping. Input is never blocked while they run.
- Minimize, maximize, restore and fullscreen: keep the native Windows animations and Snap Layouts with the custom title bar. No white or black flash, stretched frames or layout jumps; resizing reflows cleanly. Test this specifically, because custom frames often break it.
- No jank: decode and size images off the UI thread, pre-cache covers needed by a transition, fade images in, no layout shift, no first-use shader stutter.
- Measure in profile mode with frame timings on scrolling, page transitions, Now Playing and resizing. Target the display's refresh rate (at least 60 fps) and report missed frames with numbers.
- Respect Windows reduced motion and the "enable animations" switch.
- Consistent spacing, alignment, type scale and corner radii throughout, with designed empty and loading states.

## 5. Library
**Top:** custom title bar. Uppercase tabs ALBUMS, TRACKS, ARTISTS, FOLDERS, PLAYLISTS; active one bold and larger. Filled search box with underline, then open file, tag editor and settings buttons. No download or update button.

**Toolbar:** "Play all" and "Shuffle" in accent color; "Sort by" and "Order" on the right.

- **Albums:** grid of rounded cards: cover, title, "Artist • Year".
- **Tracks:** full-width table: cover flush left, Title, Artists, Album, Genres, Year, three-dot button. Hovering a cover shows a selection checkbox. Horizontal scroll when narrow. Grid/list toggle. See section 5A for clicks.
- **Artists:** large circles with names; placeholder icon unless local or embedded artist images are enabled and found.
- **Artist page:** back button; accent profile panel on the left with image, name and counts; Albums/Tracks tabs on the right; Play now, Shuffle, Play next below; multi-select button top right.
- **Album page** (see `07-album-page.png`): back button; add-to-now-playing/select and delete buttons top right (delete asks first, uses the Recycle Bin); left accent panel with large cover in a thick white rounded border, title, artist, year, track count; right panel table with track number, Track, Artists and the three-dot menu; Play now (filled), Shuffle and Play next (outlined) below the table.
- **Folders:** back button, path, grid/list toggle, show/hide hidden files (eye icon), large folder cards.
- **Playlists:** list with built-in "Liked songs" and "History" (last 100 tracks); floating pencil button to create and edit playlists; M3U import and export.
- Floating rescan button on library tabs.

**Track menu, in order:** Play next, Add to now playing, Add to playlist, Show album, Show artist, Show in file manager, File information, Edit tags, Refresh, Delete. Delete asks first and sends the file to the Recycle Bin.

**Bottom bar:** square cover flush left; title, artist, "FLAC • 1096 kb/s • 44.1 kHz • Stereo"; shuffle, previous, large rounded-square play/pause, next, repeat; the shared wave seek bar (5A) with times; add to playlist, queue, volume, audio panel. See section 5A for clicks.

## 5A. Clicks, touch and consistency
Works the same with mouse, touchpad and touchscreen, in every list, grid, queue, search result and detail page:
- Song title, cover, or empty part of a row: plays it, and opens Now Playing (setting "display upon playback").
- Artist name: that artist's page. Several artists are each clickable separately.
- Album name: that album's page. Genre name: a genre page (same layout as the artist page, listing its albums and tracks). "Unknown" values are not links.
- Three-dot button, right-click or long press: track menu. It never also plays the track.
- Selection checkbox: a small corner target on the cover (on hover, or after long press). Clicking it selects; the rest of the cover still plays. While anything is selected, row clicks toggle selection.
- Album, artist and genre cards open their page.
- Bottom bar: cover, title or empty area opens the full Now Playing screen; artist name opens the artist page; buttons and sliders only do their own job.
- Links show hover feedback. Touch targets at least 40 logical pixels. Dragging to scroll never triggers a click.
- **One shared seek bar and one playback state.** The bottom bar and Now Playing use the same widget: animated sine wave for the played part while playing, flat when paused, straight remainder. Going back from Now Playing never restarts, pauses or resets anything.
- Back returns to the previous page with the same tab, sort, search and scroll position.

## 6. Now Playing
- Back arrow top left; large empty area (lyrics appear here).
- Bottom left: square cover with rounded corners and a thick white border. Beside it: large light title, "Artists • Album • Year", audio format line.
- Full-width seek bar. The played part is an **animated white sine wave** while playing; the rest is a thin translucent line; rounded thumb. Flat when paused.
- Controls: previous, play/pause, next, shuffle, repeat, **+**, volume with slider, lyrics panel (underlined A), audio panel (speaker).
- **+** lists all playlists including Liked songs.
- Rounded-square black queue button on the right above the seek bar; opens the queue (tooltip "Playlist"; see `28-queue-panel.png`): a large rounded dialog over the dimmed screen, title "Now playing" and track count, bordered rows with position relative to the current track (-2, -1, +1, +2), an animated equalizer icon on the current one, title, artists, drag handle to reorder and a minus button to remove. It opens scrolled near the current track. Clicking a row plays it. Closing: click outside or Esc.
- Bottom right: two arrows to switch background style, and fullscreen. Fullscreen hides the title bar and back arrow.

**Backgrounds**, colors taken from the current cover, cross-fading on track change:
1. Fluid (default, see `11-now-playing-fluid.png`). This is the showpiece. Use a fragment shader: 4 to 5 colors extracted from the cover, large soft shapes warped by smooth noise, slow organic motion with no visible loop or pulsing, dithering to prevent color banding, about 800 ms cross-fade between tracks without a black flash. Handle black, white and single-color covers and songs without a cover. Keep animation smooth through resize and fullscreen. Make its settings easy to tune later.
2. Calm gradient of one dominant color.
3. Images the user picks through the Windows file dialog.

No built-in pixel art. Keep text readable on bright covers. Pause animation when hidden or minimized.

## 7. Lyrics
**Source order** for each track:
1. Inside the song file: ID3 SYLT and USLT, Vorbis/FLAC lyrics fields (including synced and unsynced variants), MP4 lyrics tags, LRC timestamps inside any of these. Handle UTF-8 and UTF-16, Hindi and other scripts, and several timestamps on one line. Prefer timed over plain when a file has both.
2. Only if the file has none: the local lyrics cache.
3. Only if still none and online lookup is enabled: LRCLIB.

No `.lrc` files, no editor, no tap-to-time, no translation.

**LRCLIB lookup** (verify the current API at https://lrclib.net/docs before coding):
- `GET https://lrclib.net/api/get` with `track_name`, `artist_name`, `album_name` (if known) and `duration` in seconds. No key. Identify the app in the User-Agent or `Lrclib-Client` header with name, version and project URL. Skip tracks without title or artist.
- Use only this exact lookup, not fuzzy search: wrong lyrics are worse than none.
- Run in the background after playback starts; never delay audio or UI. Timeout about 8 s. If the track changes, discard the old result so it can never appear on the new song.
- Offline, slow, error, rate limit or no match: show nothing. No error, toast, spinner or retry loop. Log quietly. Retry transient failures only on a later play.
- Cache results in the app's lyrics database so they work offline afterwards; cache "not found" for about a week. Never write into the user's music files. Handle instrumental and plain-only results.
- Setting "Find missing lyrics online". Ask once on first launch, explaining that title, artist, album and duration are sent to lrclib.net. Off means no requests at all. Include "Clear downloaded lyrics".

**Display:**
- Timed: left-aligned by default, above the cover; current line large and sharp; others small, dim and increasingly blurred; smooth spring scrolling; click a line to seek; word highlight and background vocals if the data has them. Long lines wrap.
- Plain: scrollable text. None: empty space, as if the feature were not there.
- Lyrics have their own bounded area and never overlap the cover, title or controls at any window size.
- Lyrics are on by default.
- **Lyrics control panel** (popup, per track): Lyrics (Global/On/Off), offset slider, reset, close. It says settings apply to this track only.

## 8. Audio panel and playback
Popup with: speed, pitch, volume boost (from 100), each with slider and number box; crossfade switch and 2 to 30 s slider; ReplayGain mode and pre-amp; exclusive audio switch.

Also: gapless playback (applies when crossfade is off), 10-band equalizer, sleep timer. libmpv has no simple built-in track crossfade, so design it deliberately (for example two player instances) and test skip, seek and pause during a fade. Recover cleanly if the output device changes or exclusive mode fails.

## 9. Settings
Back arrow; large "Settings" title that shrinks into the top bar on scroll; About (ⓘ) button. No Login.

- **Media library:** add/remove folders, Refresh, Reindex, album grouping parameters, minimum file size, visible tabs, refresh on launch, fallback covers (local folder images only).
- **Stats:** bordered table of tracks, albums, artists, genres, folders, total duration and total size.
- **Display:** theme (System, Light, Dark), AMOLED black switch, accent color, optional "use colors from album art", built-in theme presets, animation speed 50 to 1000 ms, enable animations (respect Windows reduced motion).
  - Accent popup: 4-column grid of swatches. First is a rounded square with a computer icon (follow Windows accent), then purple, blue, cyan, teal, green, olive, amber, orange, red, pink, dusty rose. Add a custom hex option. The whole app restyles at once.
- **Lyrics:** on/off; two-point size slider (default 28 and 64, range 12 to 128); alignment; font family; text color; border color; under "Advanced": blur, dim opacity, glow, animation speed, spring stiffness, presets and saved presets. Live preview.
  - Font popup: scrollable radio list with Default first, proper family names, each previewed in its font, a search box, Okay and Cancel.
- **Now playing:** modify background images (file dialog, with a way to remove them), use color palette, display upon playback, display audio format, start mix after ending (same artist or genre), add playlist to now playing.
- **Playback and extras:** gapless, crossfade and duration, ReplayGain, equalizer, sleep timer, display artist images, tag editor, theme import/export.
- **Miscellaneous:** hide secondary artists, display progress on taskbar.

**About page** (layout of `26-about.png`): accent card with my logo, "Shash Music" and version. Rows: GitHub (project repository), License (GPLv3), Terms of Use, Privacy Policy, Third-party licenses; all text readable inside the app. "Developer" section: "Made by Shashwat Kushwaha" and "Follow on GitHub" (https://github.com/Shashwatk10). Links open only when clicked and can be copied.

## 9A. Closing
**Close (X) always quits:** save state, stop audio, end the process completely. No tray icon, no minimize to tray, no background process. Minimize only minimizes. There is no mini player.

## 10. System behavior
Single instance, drag and drop, "Open with", global media keys, restore queue, position and volume on launch, keyboard shortcuts, non-English text (including Hindi), long paths, removable drives. Keyboard navigation, visible focus, readable contrast and database migrations from the first version. Verify every feature except online lyrics works with the network disabled. A corrupt file must not stop a scan. Tag writes must not be able to corrupt a file.

## 11. Milestones (in this order; each ends runnable and committed)
Do the hardest work first, while the strongest model is available. Set up the architecture, theme, motion system and shared seek bar properly at the start.
1. **Core:** project, window, logo icon, theme, quick audio check, scanner, database, Albums and Tracks, playback, queue, bottom bar. Close quits.
2. **Showpiece:** Now Playing, fluid shader, wave seek bar, embedded lyrics, transitions.
3. **Library complete:** Artists, Folders, Playlists, detail and genre pages, all clicks in 5A, track menu, search, queue panel.
4. **Features:** settings, About, online lyrics, audio panel, equalizer, crossfade, tag editor, media keys, remaining system behavior.
5. **Polish:** motion, resizing, every display size, performance, section 13 checks.
6. **Release (only when I ask):** Inno Setup installer, portable zip, README, CONTRIBUTING, CHANGELOG, SECURITY, issue templates, GitHub Actions, build guide, section 12. Ask me for the repository URL.

Do not show buttons or settings for features not built yet. Add tests for scanning, lyrics parsing, queue behavior and playlists as you build them.

When milestone 5 is done (or you are about to stop), report in under 20 lines: what works, what does not, what only I can verify, and the command to run it.

## 12. Before public release
Give me this checklist with the result of each item, marked "verified by you", "needs my test" or "failed":
- Clean build from a fresh clone, following only the README.
- Installer and portable zip run on a Windows PC without developer tools; uninstall leaves my music untouched.
- Large library scan, several hours of playback, sleep/resume, headphones unplugged.
- Every setting does what its label says; no dead buttons.
- Tag editing and delete tested on copies, including a failure midway.
- No network connections observed except lrclib.net, and none at all with online lyrics off.
- All dependency and DLL licenses are GPLv3-compatible and listed; each release links to its matching source.
- Repository contains no `reference/` folder, personal paths, music files, album art or secrets. README screenshots use artwork I have the right to show.
- Release is labelled beta (0.x) until I have used it for a while. Note in the README that unsigned installers may trigger a Windows SmartScreen warning.

## 13. Definition of done
A milestone is finished only when all of these hold. Report each one honestly; do not hide or work around failures.
- Zero analyzer errors or warnings; all tests pass; release build runs.
- No overflow, overlap or clipping: widget tests for every screen and dialog at minimum window size (960x600), 1366x768, 1440x900 and 3840x2160, with very long titles, many artists, missing tags and an empty library. Any layout exception fails the test. Popups and menus stay inside the window. The floating buttons never cover the last row (add bottom padding).
- Tests for every click target in 5A, close-to-quit, and lyrics: each embedded format, fallback order, offline, timeout, not found, and fast track skipping (use a fake server, not the real one).
- Every visible button works. Unfinished features are hidden, not dead.
- Unexpected errors are logged to a local file and never crash playback. Never silently swallow data-loss errors from tag writing, delete, playlists or the database.
- When I report a bug: reproduce it, fix the cause, add a test, and check that nearby screens still work.
