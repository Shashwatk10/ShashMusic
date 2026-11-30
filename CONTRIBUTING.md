# Contributing to Shash Music

Thank you for your interest in contributing to Shash Music!

## Guidelines
1. Keep the app local-first and offline-capable (no telemetry, analytics, or unsolicited network requests).
2. All contributions must be compatible with **GPL-3.0-only** and include the SPDX header:
   ```dart
   // SPDX-License-Identifier: GPL-3.0-only
   // Copyright (C) 2026 Shashwat Kushwaha
   ```
3. Before opening a pull request, run:
   ```powershell
   flutter analyze
   flutter test
   flutter build windows --release
   ```
4. Never commit personal music files, copyrighted album art, or the `reference/` directory.
