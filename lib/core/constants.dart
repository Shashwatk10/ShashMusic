// SPDX-License-Identifier: GPL-3.0-only
// Copyright 2026 Shashwat Kushwaha

import 'package:flutter/material.dart';

/// Application‑wide constant values.
class AppConstants {
  AppConstants._();

  // ── App identity ──────────────────────────────────────────────────────
  static const String appName = 'Shash Music';
  static const String version = '1.0.0';
  static const String author = 'Shashwat Kushwaha';
  static const String githubUrl = 'https://github.com/Shashwatk10';
  static const String linkedinUrl = 'https://www.linkedin.com/in/shashwat-kushwaha/';
  static const String repoUrl = 'https://github.com/Shashwatk10/ShashMusic';
  static const String license = 'GPL-3.0-only';

  // ── Layout ────────────────────────────────────────────────────────────
  static const double bottomBarHeight = 96;
  static const double tableRowHeight = 52;
  static const double albumCoverSize = 150;
  static const double gridGap = 16;
  static const double nowPlayingCoverSize = 250;
  static const Size minWindowSize = Size(960, 600);

  // ── Audio ─────────────────────────────────────────────────────────────
  static const List<String> supportedAudioExtensions = [
    'mp3',
    'flac',
    'm4a',
    'aac',
    'ogg',
    'opus',
    'wav',
    'wma',
    'aiff',
    'ape',
    'wv',
  ];

  // ── Storage ───────────────────────────────────────────────────────────
  static const String appDataDirName = 'ShashMusic';
}
