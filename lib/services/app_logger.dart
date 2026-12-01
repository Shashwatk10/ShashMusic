// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Shashwat Kushwaha

import 'dart:io';

/// Crash-safe local file logger that flushes immediately to
/// `%LOCALAPPDATA%\ShashMusic\shash_music.log`.
class AppLogger {
  AppLogger._();

  static File? _logFile;
  static const int _maxLogBytes = 5 * 1024 * 1024; // 5 MB

  static void initialize(String logPath) {
    final file = File(logPath);
    try {
      if (file.existsSync() && file.lengthSync() > _maxLogBytes) {
        final prev = File('$logPath.prev');
        if (prev.existsSync()) prev.deleteSync();
        file.renameSync(prev.path);
      }
    } catch (_) {}
    _logFile = file;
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
