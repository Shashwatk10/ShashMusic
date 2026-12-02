// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Shashwat Kushwaha

import 'win32_platform_bridge.dart';

/// Platform-specific operations (file/folder dialogs, recycle bin, etc.).
///
/// Kept behind an abstract interface so macOS can be added later.
abstract class PlatformBridge {
  static PlatformBridge? _instance;
  static PlatformBridge get instance => _instance ??= Win32PlatformBridge();

  /// Opens a native file picker filtered to supported audio files.
  /// Returns the selected file path, or `null` if cancelled.
  Future<String?> pickAudioFile();

  /// Opens a native file picker filtered to image files.
  /// Returns the selected file path, or `null` if cancelled.
  Future<String?> pickImageFile();

  /// Opens a native folder picker.
  /// Returns the selected directory path, or `null` if cancelled.
  Future<String?> pickFolder({String title = 'Select Music Folder'});

  /// Moves [filePath] to the OS Recycle Bin / Trash.
  /// Returns `true` if successful.
  Future<bool> moveToTrash(String filePath);

  /// Reveals [filePath] in the OS file manager.
  Future<void> showInFileManager(String filePath);

  /// Enters or exits borderless fullscreen, restoring prior floating/maximized bounds.
  Future<void> setBorderlessFullscreen(bool enabled);
}
