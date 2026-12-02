<div align="center">

<img src="assets/branding/logo.png" width="124" alt="Shash Music Logo" />

<h1>Shash Music</h1>

<p><strong>A fast, local-first, offline music player for Windows — your music stays on your PC.</strong></p>

<p>
  <a href="../../releases/latest">
    <img src="https://img.shields.io/badge/Download-v1.0.0-4CAF50?style=for-the-badge&logo=windows&logoColor=white" alt="Download v1.0.0" />
  </a>
  <img src="https://img.shields.io/badge/Platform-Windows%2010%2F11%20x64-0078D4?style=for-the-badge" alt="Windows 10/11 x64" />
  <img src="https://img.shields.io/badge/Built%20with-Flutter-02569B?style=for-the-badge&logo=flutter&logoColor=white" alt="Built with Flutter" />
  <a href="LICENSE">
    <img src="https://img.shields.io/badge/License-GPL--3.0--only-blue?style=for-the-badge" alt="GPL-3.0-only" />
  </a>
</p>

<p>
  <a href="#-download">Download</a> •
  <a href="#-screenshots">Screenshots</a> •
  <a href="#-features">Features</a> •
  <a href="#-privacy">Privacy</a> •
  <a href="#-build-from-source">Build from Source</a>
</p>

<br/>

<img src="docs/screenshots/albums.png" alt="Shash Music Albums Library" width="92%" />

</div>

---

## 📥 Download

Get the latest release from the **[Releases page](../../releases/latest)**.

| Package | How to run |
| --- | --- |
| **Installer** *(if listed)* | Run the setup executable. |
| **Portable** | Extract the full `.zip` archive, then launch `shash_music.exe`. |

> [!NOTE]
> Requires **64-bit Windows (10/11)**. Because builds are not code-signed, Windows SmartScreen may show *"Windows protected your PC"*. Click **More info** → **Run anyway** only if you downloaded it from this repository.

---

## 🖼️ Screenshots

| Now Playing | Album View | Artist View |
| :---: | :---: | :---: |
| <img src="docs/screenshots/now-playing.png" alt="Now Playing" /> | <img src="docs/screenshots/album-page.png" alt="Album page" /> | <img src="docs/screenshots/artist-page.png" alt="Artist page" /> |

---

## ✨ Features

<table>
<tr>
<td width="50%" valign="top">

<h3>📚 Library & Discovery</h3>

- Scan local music folders (FLAC, MP3, M4A, AAC, OGG, Opus, WAV, and more)
- **Albums**, **Tracks**, **Artists**, **Folders**, and **Playlists** views
- Unified search grouped into **Albums**, **Artists**, and **Tracks**
- Sort by **Date Added**, **Year**, or **A-Z** (ascending or descending)
- Custom playlists, **Liked songs**, and listening history
- Built-in **Tag Editor** accessible directly from the header

</td>
<td width="50%" valign="top">

<h3>🎨 Now Playing & Lyrics</h3>

- Moving **fluid background** coloured from album art, plus solid colour and custom image modes
- Synced lyrics read from embedded tags and local `.lrc` files
- Customizable lyric **font** (system font picker), **size**, **colour**, and **alignment**
- Optional online lyrics via [LRCLIB](https://lrclib.net) (**off by default**)
- **Wave seek bar**, queue, shuffle, repeat, and borderless **fullscreen**

</td>
</tr>
<tr>
<td width="50%" valign="top">

<h3>🎧 Audio Engine</h3>

- Powered by **libmpv** for reliable high-res playback
- **10-band Equalizer** and independent **speed & pitch** control
- **Crossfade**, **ReplayGain**, volume boost, and **sleep timer**

</td>
<td width="50%" valign="top">

<h3>🪟 Windows Integration</h3>

- **Media keys** and Windows media controls (SMTC)
- Remembers your **settings**, **last song**, **queue**, and **window state**
- Custom **accent colours** and dark themes
- *Coming later:* Miniplayer

</td>
</tr>
</table>

---

## 🔒 Privacy

No accounts, no ads, no analytics, and no payments. Your library, playlists, and settings stay locally on your PC. The only optional network feature is online lyrics, which remains off until you enable it.

See [PRIVACY.md](PRIVACY.md) and [TERMS.md](TERMS.md) for full details.

---

## 🛠️ Build from Source

**Prerequisites:** Windows 10/11 x64, the Flutter version pinned in [`.github/workflows`](.github/workflows/windows-build.yml), and Visual Studio with **Desktop development with C++**.

```bash
flutter pub get
flutter test
flutter build windows --release
```

The compiled app is output to `build\windows\x64\runner\Release\`.

---

## 💡 Inspiration

Inspired by [Harmonoid](https://github.com/harmonoid/harmonoid), one of the best music players. Shash Music is an independent project with its own code and assets. It is not affiliated with or endorsed by Harmonoid.

---

## 👤 Author

Made by **Shashwat Kushwaha** — [GitHub](https://github.com/Shashwatk10) · [LinkedIn](https://www.linkedin.com/in/shashwat-kushwaha/)

---

## 📄 License

Licensed under [GPL-3.0-only](LICENSE). Third-party components and notices are listed in [THIRD_PARTY_LICENSES](THIRD_PARTY_LICENSES).

Album artwork and lyrics visible in screenshots belong to their respective owners and are not covered by this license.
