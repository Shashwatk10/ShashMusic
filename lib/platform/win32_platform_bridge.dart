// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Shashwat Kushwaha

import 'dart:ffi';
import 'dart:io';

import 'package:ffi/ffi.dart';
import 'package:flutter/services.dart';
import 'package:win32/win32.dart';

import 'package:shash_music/services/app_logger.dart';
import 'platform_bridge.dart';

/// Windows implementation of [PlatformBridge].
///
/// File and folder dialogs are handled via a native C++ MethodChannel
/// (`shash_music/platform_dialogs`) using `IFileOpenDialog` so COM lifetimes
/// are managed safely by MSVC without Dart FFI pointer pitfalls.
class Win32PlatformBridge implements PlatformBridge {
  static const MethodChannel _dialogChannel =
      MethodChannel('shash_music/platform_dialogs');

  @override
  Future<String?> pickAudioFile() async {
    AppLogger.log('pickAudioFile: invoking native channel');
    final result = await _dialogChannel.invokeMethod<String>(
      'pickAudioFile',
      {'title': 'Open Audio File'},
    );
    AppLogger.log('pickAudioFile: returned "$result"');
    return (result == null || result.isEmpty) ? null : result;
  }

  @override
  Future<String?> pickImageFile() async {
    AppLogger.log('pickImageFile: invoking native channel');
    final result = await _dialogChannel.invokeMethod<String>(
      'pickImageFile',
      {'title': 'Select Background Image'},
    );
    AppLogger.log('pickImageFile: returned "$result"');
    return (result == null || result.isEmpty) ? null : result;
  }

  @override
  Future<String?> pickFolder({String title = 'Select Music Folder'}) async {
    AppLogger.log('pickFolder: invoking native channel');
    final result = await _dialogChannel.invokeMethod<String>(
      'pickFolder',
      {'title': title},
    );
    AppLogger.log('pickFolder: returned "$result"');
    return (result == null || result.isEmpty) ? null : result;
  }

  @override
  Future<bool> moveToTrash(String filePath) async {
    final op = calloc<SHFILEOPSTRUCT>();
    // SHFileOperation requires double-null-terminated string.
    final fromPtr = '$filePath\u0000'.toNativeUtf16();
    try {
      op.ref
        ..hwnd = GetForegroundWindow()
        ..wFunc = FO_DELETE
        ..pFrom = fromPtr
        ..fFlags = FOF_ALLOWUNDO | FOF_NOCONFIRMATION | FOF_SILENT;

      final result = SHFileOperation(op);
      return result == 0 && op.ref.fAnyOperationsAborted == 0;
    } finally {
      free(op);
      free(fromPtr);
    }
  }

  @override
  Future<void> showInFileManager(String filePath) async {
    await Process.run('explorer.exe', ['/select,', filePath]);
  }

  @override
  Future<void> setBorderlessFullscreen(bool enabled) async {
    try {
      final diag = await _dialogChannel.invokeMethod<String>(
        'setBorderlessFullscreen',
        {'enabled': enabled},
      );
      if (diag != null && diag.isNotEmpty) {
        AppLogger.log('fullscreen($enabled): $diag');
      }
    } catch (_) {}
  }
}
