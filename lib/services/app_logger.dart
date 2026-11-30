// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Shashwat Kushwaha

import 'dart:io';

/// Lightweight local file logger that appends errors to `%LOCALAPPDATA%\ShashMusic\shash_music.log`.
class AppLogger {
  AppLogger._();

  static File? _logFile;

  static void initialize(String logPath) {
    _logFile = File(logPath);
  }

  static void log(String message, [Object? error, StackTrace? stack]) {
    final ts = DateTime.now().toIso8601String();
    final line = StringBuffer('[$ts] $message');
    if (error != null) line.write(' | $error');
    if (stack != null) line.write('\n$stack');
    try {
      _logFile?.writeAsStringSync(
        '$line\n',
        mode: FileMode.append,
        flush: true,
      );
    } catch (_) {
      // Never crash the app if logging fails.
    }
  }
}
