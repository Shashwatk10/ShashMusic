// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Shashwat Kushwaha

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:shash_music/services/cover_service.dart';

/// Shared cover art widget that uses disk-cached thumbnails, [ResizeImage]
/// with 200% DPI [cacheWidth], and a layout-shift-free fade-in.
class CoverImage extends StatelessWidget {
  const CoverImage({
    super.key,
    required this.coverPath,
    required this.cacheWidth,
    this.iconSize = 24,
    this.fit = BoxFit.cover,
  });

  final String? coverPath;
  final int cacheWidth;
  final double iconSize;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    if (coverPath == null || coverPath!.isEmpty) {
      return _placeholder(cs);
    }

    final resolved = CoverThumbnailService.resolvePath(coverPath!, cacheWidth);
    return RepaintBoundary(
      child: Image(
        image: ResizeImage(
          FileImage(File(resolved)),
          width: cacheWidth,
        ),
        fit: fit,
        gaplessPlayback: true,
        frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
          if (wasSynchronouslyLoaded) return child;
          return AnimatedOpacity(
            opacity: frame == null ? 0.0 : 1.0,
            duration: const Duration(milliseconds: 140),
            curve: Curves.easeOut,
            child: child,
          );
        },
        errorBuilder: (_, _, _) => _placeholder(cs),
      ),
    );
  }

  Widget _placeholder(ColorScheme cs) {
    return Container(
      color: cs.surfaceContainerHighest,
      alignment: Alignment.center,
      child: Icon(
        Icons.music_note,
        size: iconSize,
        color: cs.onSurface.withValues(alpha: 0.3),
      ),
    );
  }
}
