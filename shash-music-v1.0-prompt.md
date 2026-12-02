# Shash Music v1.0.0: first stable release

You are working on the existing Shash Music Flutter project (v0.2.0, published). v1.0.0 is the first non pre-release. Goal: polished, smooth, reliable. Read PROGRESS.md and the new screenshots first:

- reference/32-shash-now-playing-current.png: our fluid screen now (not good enough)
- reference/33-harmonoid-now-playing-lyrics.png: target background, lyrics style, button row
- reference/34-harmonoid-search-header.png: target header and search results
- reference/35-shash-search-current.png: our header and search now
- assets/icons/tag_editor.png, assets/icons/miniplayer.png: new header icons (white on transparent, tint with theme colour)

## 0. Rules
- No subagents. Limited credits: be economical.
- Branch `v1.0` from the default branch. Commit after each numbered section and update PROGRESS.md, so work can resume.
- Do not break anything that works, above all folder scanning and library loading (these crashed before). Do not rewrite them without need. Database changes need migrations that keep library, playlists, likes and settings.
- Never commit reference/, music, databases or logs. Do not push, tag or release.
- Keep CI green: `flutter analyze --no-fatal-infos`, `flutter test`, `flutter build windows --release`.
- For every bug: reproduce, find the root cause, fix, verify. Do not mark anything done only because it compiles.

## 1. Smoothness (highest priority)
RAM is not a priority; use bounded caches freely. No leaks.

Measure first in `flutter run --profile` with DevTools on the real library (about 658 FLAC). Record UI and raster frame times in PERF.md, before and after, for:
a) switching Albums/Tracks/Artists/Folders/Playlists tabs
b) opening Albums and Artists and scrolling them fast
c) opening an album or artist page
d) opening and closing Now Playing with the fluid background
e) changing song while Now Playing is open

Target: no visible stutter; frame times within the display's refresh budget (state the refresh rate), including the first time each screen opens. Fix what the profile shows. Check at least:
- Images: never decode full-size art in grids or lists. Generate thumbnails once, cache on disk, use cacheWidth for 200% scaling, precache just ahead of scroll, fade in without layout shift.
- Tabs: keep built tabs alive, preserve scroll position, precompute sorted and grouped lists (not inside build).
- Lists and grids: lazy builders, fixed item extents, RepaintBoundary where it helps.
- Move scanning, tag and art reading, palette extraction, database queries, lyric parsing and file I/O off the UI isolate.
- Position updates must rebuild only the seek bar and active lyric, never the whole screen.
- Remove or cache expensive blur, shadow, opacity and clip layers.
- Now Playing: warm up the shader at startup, precompute palette and art for the current and next track, and do no heavy loading during the transition.
- Pause animations when minimised or not visible.

## 2. Fluid background
Compare reference 32 and 33. Ours has patchy, high-contrast blobs with visible shapes. The target is very soft, wide, low-contrast colour fields that blend with no edges or spots, darker behind lyrics and text, with slow continuous liquid movement that is still clearly alive.
- Keep colour extraction from the cover. Black-and-white covers give smooth greys; colourful covers give rich colour.
- Crossfade colours between songs (about 600-900 ms).
- Dither to prevent banding. Render at reduced resolution and upscale smoothly.
- Controls and text must stay readable on bright covers.
- Keep the static solid-colour background and user image options working.

Use the tested starting point in reference/fluid/fluid_bg_reference.frag (preview.png shows three moments in time for grey, warm and cool colours). Replace the current shader code in shaders/fluid_bg.frag with it and adapt the Dart side:
- Follow the uniform order written in the file. uC0 is the darkest palette colour; uC1 to uC3 are the other three, strongest first. If a cover has too few colours, derive shades from the ones it has.
- uTime is accumulated seconds from a Ticker. Do not restart it on song change or rebuild. Wrap it only in a way that causes no visible jump.
- Do song-change colour crossfades in Dart by interpolating the colour uniforms.
- It was rendered in WebGL only, not compiled with Flutter. Compile it, compare the running app with preview.png and reference 33, and fix any difference (including a vertical flip).
- You may tune speed (0.16) and brightness limit (0.42), but do not add hard shapes, high contrast or extra noise octaves.

## 3. Bugs
1. Pitch does nothing in the audio panel (still, after v0.2). Read the installed media_kit source for setPitch and setRate. Check that every player (including the crossfade player) is created with `PlayerConfiguration(pitch: true)`. Likely cause to confirm: setPitch/setRate work through mpv's `speed` and `af` properties, and our equalizer or ReplayGain code overwrites `af` (or the reverse). If so, build one combined filter chain in one place. Pitch must work together with speed, EQ and crossfade, survive track changes and restarts, and reset cleanly. Log the live `af` and `speed` values to prove it.
2. Lyrics disappear after "clear online lyrics cache". Embedded and local lyrics must always be read from the song or local file and never be touched by this action. Clear only entries fetched from the web. Lyrics already affected must come back without a rescan by the user. Add a test. Order stays: embedded, then cached online, then online fetch if enabled.
3. Online lyrics must be OFF by default. Remove the first-launch question; the user turns it on in Settings. Keep the choice of users who already turned it on. No network requests while off. Update PRIVACY.md and README.
4. Accidental floating window: while using an album page and elsewhere, clicking or dragging content sometimes restores the maximized window into a floating one. Restrict window drag and double-click-to-maximize to empty title bar space only. No content area, button, list or search box may move the window.
5. Remove the checkbox that appears when hovering cover art in Tracks.

## 4. Hover and click feedback
One shared hover/pressed style for the whole app: a subtle lighter overlay with a short (about 120 ms) fade, plus the pointer cursor on clickable things. Apply to album page track rows, track tables, album and artist cards, folders, playlists, search results, queue, menus, settings rows, header and playback buttons. The playing track stays distinct from hover. Hover must not shift layout or rebuild the list.

## 5. Header, navigation, tags
- Open on the TRACKS tab by default.
- Header as in reference 34: a slim title bar row holding only the window buttons, then one row with logo and tabs on the left, and search box (about 280x40 logical at 1440x900) and icons on the right. Search box and icons share one vertical centre with even spacing. No overlap at smaller window sizes or other scaling.
- Right side order: search, miniplayer icon, tag editor icon, settings.
- Remove the folder icon. First check that adding and managing music folders is fully available in Settings; move anything only that icon did (such as opening a single file) there.
- Tag editor icon: opens the existing tag editor for the current track; with nothing loaded, show a searchable track picker. Saving must stay safe for files, including the one currently playing.
- Miniplayer icon: opens a small centred "liquid glass" card (frosted, translucent, soft highlight border, rounded) saying "Miniplayer is coming in a future update". The app behind is blurred and dimmed. Click outside or press Esc to close. Smooth scale and fade. Nothing else; do not build a miniplayer.

## 6. Search
Typing shows one results view over the current tab, as in reference 34: sections Albums (cover cards), Artists (circles), Tracks (bordered table with the same columns as the Tracks tab). Hide empty sections; show a clear "no results" state. Cards and rows open and play as elsewhere. Match title, artist, album and genre, case-insensitive. Debounce (about 150 ms), query off the UI isolate, never drop typing. Clearing returns to the previous tab and scroll position. Space typed in the box must not pause playback.

## 7. Sorting
Sort options are only: Year, A-Z, Date Added, each with Ascending/Descending. Apply to Tracks and Albums (table and grid). Views where an option has no meaning (artists) show only what applies. Date Added uses file creation time. Remember the choice; map removed saved options to Date Added.

## 8. Lyrics and Now Playing
- Rename alignment options to Left, Middle, Right (keep saved values working).
- Style as in reference 33: current line very large and heavy, other lines smaller and dim, soft blur increasing with distance, smooth spring scroll. Cache or limit the blur so it never causes dropped frames.
- Font picker: list every font installed on this PC, both system-wide and per-user (%LOCALAPPDATA%\Microsoft\Windows\Fonts), grouped by family with all weights, searchable, with preview. Load the chosen face so that e.g. SF Pro Display Heavy (weight 800) really renders. Verify the rendered face changes. Remember it; fall back safely if the font is removed; handle broken font files without crashing.
- Do NOT bundle, copy into the repo or redistribute SF Pro or any other font without an open licence. For the default heavy lyric font you may bundle an OFL font such as Inter and list it in THIRD_PARTY_LICENSES.
- Reference 33 has a "+" button after repeat. If ours is missing, add it: adds the current song to any playlist, including Liked.

## 9. Finish
- Test on the release build: first run with empty data, upgrade from v0.2.0 data, scan, play, shuffle, seek, close and reopen, every item above, window at several sizes, long titles, songs without art or lyrics, missing or corrupt files.
- Version 1.0.0 in pubspec, About and exe properties. Update CHANGELOG (only what really works), README, PROGRESS.md.
- Report a table of every item above: fixed / partly / not fixed, how you verified it, and what I must check by hand. Be honest. Then stop. Do not push; I will test first.
