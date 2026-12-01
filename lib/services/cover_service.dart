// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Shashwat Kushwaha

import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;

/// Generates and caches downscaled cover thumbnails on disk so grids and lists
/// never decode full-resolution album art repeatedly, and precaches upcoming
/// items ahead of scroll.
class CoverThumbnailService {
  CoverThumbnailService._();

  static final Map<String, String> _thumbPathCache = {};
  static final Set<String> _inFlight = {};
  static int _activeJobs = 0;
  static const int _maxConcurrent = 2;
  static const int _maxPathCacheEntries = 500;

  /// Returns the cached thumbnail path if it already exists on disk, or
  /// schedules background thumbnail generation and returns [coverPath] for now.
  static String resolvePath(String coverPath, int targetWidth) {
    final key = '$coverPath|$targetWidth';
    final cached = _thumbPathCache[key];
    if (cached != null) return cached;

    final thumbPath = _thumbPathFor(coverPath, targetWidth);
    if (File(thumbPath).existsSync()) {
      _thumbPathCache[key] = thumbPath;
      return thumbPath;
    }

    _scheduleGenerate(coverPath, thumbPath, targetWidth, key);
    return coverPath;
  }

  /// Precaches [coverPath] at [targetWidth] into Flutter's [imageCache].
  static Future<void> precache(
    BuildContext context,
    String? coverPath, {
    int targetWidth = 300,
  }) async {
    if (coverPath == null || coverPath.isEmpty || !context.mounted) return;
    if (_activeJobs >= _maxConcurrent) return;
    final resolved = resolvePath(coverPath, targetWidth);
    final file = File(resolved);
    if (!file.existsSync()) return;
    try {
      final provider = ResizeImage(FileImage(file), width: targetWidth);
      await precacheImage(provider, context, onError: (_, _) {});
    } catch (_) {}
  }

  static String _thumbPathFor(String coverPath, int targetWidth) {
    final dir = p.dirname(coverPath);
    final base = p.basenameWithoutExtension(coverPath);
    final thumbsDir = p.join(dir, 'thumbs');
    return p.join(thumbsDir, '${base}_$targetWidth.png');
  }

  static Future<void> _scheduleGenerate(
    String coverPath,
    String thumbPath,
    int targetWidth,
    String key,
  ) async {
    if (_inFlight.contains(key) || _activeJobs >= _maxConcurrent) return;
    _inFlight.add(key);
    _activeJobs++;
    ui.Codec? codec;
    ui.FrameInfo? frame;
    try {
      final src = File(coverPath);
      if (!src.existsSync()) return;
      final bytes = await src.readAsBytes();
      codec = await ui.instantiateImageCodec(
        bytes,
        targetWidth: targetWidth,
      );
      frame = await codec.getNextFrame();
      final bd = await frame.image.toByteData(format: ui.ImageByteFormat.png);
      if (bd == null) return;

      final outFile = File(thumbPath);
      if (!outFile.parent.existsSync()) {
        outFile.parent.createSync(recursive: true);
      }
      await outFile.writeAsBytes(bd.buffer.asUint8List(), flush: false);
      if (_thumbPathCache.length >= _maxPathCacheEntries) {
        _thumbPathCache.remove(_thumbPathCache.keys.first);
      }
      _thumbPathCache[key] = thumbPath;
    } catch (_) {
      // Fall back to original coverPath if thumbnail generation fails.
    } finally {
      frame?.image.dispose();
      codec?.dispose();
      _inFlight.remove(key);
      _activeJobs--;
    }
  }
}
