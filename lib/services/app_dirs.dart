// SPDX-License-Identifier: GPL-3.0-only
// Copyright 2026 Shashwat Kushwaha

import 'dart:io';

import 'package:path/path.dart' as p;

import 'package:shash_music/core/constants.dart';

/// Resolves and creates all application data directories.
class AppDirs {
  late final String root;

  // ── Derived paths ─────────────────────────────────────────────────────
  String get dbPath => p.join(root, 'library.db');
  String get lyricsDbPath => p.join(root, 'lyrics.db');
  String get coversDir => p.join(root, 'covers');
  String get artistImagesDir => p.join(root, 'artist_images');
  String get backgroundsDir => p.join(root, 'backgrounds');
  String get logFile => p.join(root, 'shash_music.log');

  /// Resolves the root directory from `%LOCALAPPDATA%` and ensures every
  /// subdirectory exists.
  Future<void> initialize() async {
    final localAppData = Platform.environment['LOCALAPPDATA'];
    if (localAppData == null || localAppData.isEmpty) {
      throw StateError('LOCALAPPDATA environment variable is not set.');
    }

    root = p.join(localAppData, AppConstants.appDataDirName);

    await Future.wait([
      Directory(root).create(recursive: true),
      Directory(coversDir).create(recursive: true),
      Directory(artistImagesDir).create(recursive: true),
      Directory(backgroundsDir).create(recursive: true),
    ]);
  }
}
