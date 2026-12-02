# Changelog

## [1.0.0] - 2026-12-02
The first stable release.

### New
- Search results grouped into albums, artists and tracks
- Sorting by Date Added, Year or A-Z
- Installed-font picker for lyrics and refreshed lyric styling
- New fluid Now Playing background
- Tag editor button in the header
- Miniplayer preview card
- Hover and press feedback across the app
- Opens on the Tracks tab

### Changed
- Online lyrics are off by default
- Now Playing opens and closes instantly

### Fixed
- Crashes while scrolling, sorting and skipping songs quickly
- Pitch control
- Embedded lyrics disappearing after clearing the online lyrics cache
- Fullscreen and window layout issues

## [0.2.0] - 2026-12-01
### Added
- Native Windows media controls (SMTC) with artwork, timeline, and media keys
- Tracks table and grid views, plus per-tab scroll state
- Lyrics settings (visibility, size range, alignment, system font picker, colours)
- Album and Artist detail page transitions and clickable artist links in Now Playing

### Fixed
- Shuffle queue repeats, global Spacebar play/pause, and pitch + EQ filter chaining
- Preserved library and playlists when upgrading from v0.1.0, and pruned deleted tracks on rescan
- Restored preferences, last track/queue/position, and window bounds on launch

## [0.1.0] - 2026-11-30
### Added
- Initial Windows release with local library scanning (`library.db`), Albums/Tracks/Artists/Folders/Playlists views, Now Playing with lyrics and audio controls, and tag editing.
