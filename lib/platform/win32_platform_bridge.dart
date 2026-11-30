// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Shashwat Kushwaha

import 'dart:ffi';
import 'dart:io';

import 'package:ffi/ffi.dart';
import 'package:win32/win32.dart';

import 'package:shash_music/services/app_logger.dart';
import 'platform_bridge.dart';

/// Windows implementation of [PlatformBridge] using Win32 APIs.
class Win32PlatformBridge implements PlatformBridge {
  @override
  Future<String?> pickAudioFile() async {
    final ofn = calloc<OPENFILENAME>();
    final fileBuffer = wsalloc(1024);
    final filterStr =
        'Audio Files\u0000*.mp3;*.flac;*.m4a;*.aac;*.ogg;*.opus;*.wav;*.wma;*.aiff;*.ape;*.wv\u0000'
        'All Files\u0000*.*\u0000\u0000';
    final filterPtr = filterStr.toNativeUtf16();
    final titlePtr = 'Open Audio File'.toNativeUtf16();

    try {
      ofn.ref
        ..lStructSize = sizeOf<OPENFILENAME>()
        ..hwndOwner = GetForegroundWindow()
        ..lpstrFilter = filterPtr
        ..lpstrFile = fileBuffer
        ..nMaxFile = 1024
        ..lpstrTitle = titlePtr
        ..Flags = OFN_FILEMUSTEXIST | OFN_PATHMUSTEXIST | OFN_NOCHANGEDIR;

      final ok = GetOpenFileName(ofn);
      if (ok == 0) return null;
      final path = fileBuffer.toDartString();
      return path.isEmpty ? null : path;
    } finally {
      free(ofn);
      free(fileBuffer);
      free(filterPtr);
      free(titlePtr);
    }
  }

  @override
  Future<String?> pickFolder({String title = 'Select Music Folder'}) async {
    AppLogger.log('pickFolder: start');
    final hrInit = CoInitializeEx(nullptr, COINIT.COINIT_APARTMENTTHREADED);
    AppLogger.log('pickFolder: CoInitializeEx hr=0x${hrInit.toRadixString(16)}');
    final dialog = FileOpenDialog.createInstance();
    final titlePtr = title.toNativeUtf16();
    final pOptions = calloc<Uint32>();
    final pItem = calloc<Pointer<COMObject>>();
    final pPath = calloc<Pointer<Utf16>>();

    try {
      dialog.getOptions(pOptions);
      dialog.setOptions(
        pOptions.value |
            FILEOPENDIALOGOPTIONS.FOS_PICKFOLDERS |
            FILEOPENDIALOGOPTIONS.FOS_FORCEFILESYSTEM,
      );
      dialog.setTitle(titlePtr);

      AppLogger.log('pickFolder: calling dialog.show');
      final hr = dialog.show(GetForegroundWindow());
      AppLogger.log('pickFolder: dialog.show returned hr=0x${hr.toRadixString(16)}');
      if (FAILED(hr)) return null;

      if (FAILED(dialog.getResult(pItem)) || pItem.value == nullptr) return null;
      final item = IShellItem(pItem.value);
      try {
        if (FAILED(item.getDisplayName(SIGDN.SIGDN_FILESYSPATH, pPath)) ||
            pPath.value == nullptr) {
          return null;
        }
        final path = pPath.value.toDartString();
        AppLogger.log('pickFolder: returned "$path"');
        return path.isEmpty ? null : path;
      } finally {
        if (pPath.value != nullptr) CoTaskMemFree(pPath.value);
        // Detach from win32's Finalizer before manual release to prevent
        // use-after-free (0xC0000005) when GC runs later.
        item.detach();
        item.release();
        free(item.ptr);
      }
    } finally {
      free(titlePtr);
      free(pOptions);
      free(pItem);
      free(pPath);
      dialog.detach();
      dialog.release();
      free(dialog.ptr);
      if (hrInit == S_OK) {
        CoUninitialize();
      }
      AppLogger.log('pickFolder: cleanup done');
    }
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
}
