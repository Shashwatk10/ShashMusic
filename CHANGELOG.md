# Changelog

## [0.1.0] - 2026-11-30 (Initial Beta)
### Added
- Core Windows desktop shell with custom title bar, Material 3 dynamic accent theming, and close-to-quit.
- Isolate-batched library scanner (`flutter_taglib`) and SQLite library database (`library.db`).
- Albums, Tracks, Artists, Folders, and Playlists (*Liked songs*, *History*, M3U import/export) views, plus Album/Artist/Genre detail pages.
- Now Playing screen with GLSL fluid shader background, gradient/image modes, shared `WaveSeekBar`, and fullscreen mode.
- Embedded lyrics parser (ID3 `SYLT`/`USLT`, FLAC/Vorbis, MP4, LRC) and optional offline-cached LRCLIB lookup (`lyrics.db`).
- Audio control panel (speed, pitch, volume boost, crossfade, ReplayGain, exclusive audio, 10-band EQ, sleep timer).
- Safe copy-and-swap tag editor, native Win32 file/folder picker, Recycle Bin delete, and Settings/About pages.
