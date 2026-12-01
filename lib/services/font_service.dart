// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Shashwat Kushwaha

import 'dart:io';
import 'dart:isolate';

import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;

class InstalledFontEntry {
  const InstalledFontEntry({
    required this.name,
    required this.familyGroup,
    required this.filePath,
  });

  final String name;
  final String familyGroup;
  final String filePath;
}

/// Discovers system-wide and per-user Windows fonts and dynamically loads
/// chosen `.ttf`/`.otf` faces into Flutter's [FontLoader] safely.
class SystemFontService {
  SystemFontService._();

  static List<InstalledFontEntry>? _cachedEntries;
  static final Set<String> _loadedFonts = {};
  static final Set<String> _failedFonts = {};

  static Future<List<InstalledFontEntry>> discoverFonts() async {
    if (_cachedEntries != null) return _cachedEntries!;

    final localAppData = Platform.environment['LOCALAPPDATA'] ?? '';
    final winDir = Platform.environment['WINDIR'] ?? r'C:\Windows';
    final dirs = [
      p.join(winDir, 'Fonts'),
      if (localAppData.isNotEmpty)
        p.join(localAppData, 'Microsoft', 'Windows', 'Fonts'),
    ];

    final dirsCopy = List<String>.from(dirs);
    final entries =
        await Isolate.run(() => _discoverFontsInIsolate(dirsCopy));

    _cachedEntries = entries;
    return entries;
  }

  static String _familyGroupFor(String fileName) {
    final cleaned = fileName
        .replaceAll('_', ' ')
        .replaceAll('-', ' ')
        .replaceAll(
          RegExp(
            r'\b(Thin|ExtraLight|UltraLight|Light|Regular|Book|Medium|SemiBold|DemiBold|Bold|ExtraBold|UltraBold|Heavy|Black|Italic|Oblique)\b',
            caseSensitive: false,
          ),
          '',
        )
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    return cleaned.isEmpty ? fileName : cleaned;
  }

  /// Dynamically loads [fontName] from disk if available so the exact weight/
  /// face renders in Flutter. Returns the usable `fontFamily` name or `null`
  /// to fall back safely if the font is missing or broken.
  static Future<String?> ensureFontLoaded(String fontName) async {
    if (fontName.isEmpty || fontName == 'Default') return null;
    if (_loadedFonts.contains(fontName)) return fontName;
    if (_failedFonts.contains(fontName)) return null;

    final entries = await discoverFonts();
    InstalledFontEntry? match;
    final lower = fontName.toLowerCase();
    for (final e in entries) {
      if (e.name.toLowerCase() == lower) {
        match = e;
        break;
      }
    }
    if (match == null) {
      // Built-in Windows family name (e.g. 'Segoe UI', 'Arial') may not match
      // a single filename stem; allow Flutter's system font fallback safely.
      return fontName;
    }

    try {
      final bytes = await File(match.filePath).readAsBytes();
      if (bytes.isEmpty) {
        _failedFonts.add(fontName);
        return null;
      }
      final loader = FontLoader(fontName);
      loader.addFont(Future.value(ByteData.sublistView(bytes)));
      await loader.load();
      _loadedFonts.add(fontName);
      return fontName;
    } catch (_) {
      _failedFonts.add(fontName);
      return null;
    }
  }
}

/// Discovers installed system fonts off the UI isolate with plain paths only.
List<InstalledFontEntry> _discoverFontsInIsolate(List<String> dirs) {
  final byName = <String, InstalledFontEntry>{};
  for (final dirPath in dirs) {
    final dir = Directory(dirPath);
    if (!dir.existsSync()) continue;
    try {
      for (final entity in dir.listSync()) {
        if (entity is! File) continue;
        final ext = p.extension(entity.path).toLowerCase();
        if (ext != '.ttf' && ext != '.otf') continue;
        final base = p.basenameWithoutExtension(entity.path);
        if (base.isEmpty) continue;
        byName.putIfAbsent(
          base.toLowerCase(),
          () => InstalledFontEntry(
            name: base,
            familyGroup: SystemFontService._familyGroupFor(base),
            filePath: entity.path,
          ),
        );
      }
    } catch (_) {}
  }
  final list = byName.values.toList()
    ..sort((a, b) {
      final g =
          a.familyGroup.toLowerCase().compareTo(b.familyGroup.toLowerCase());
      return g != 0 ? g : a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });
  return list;
}
