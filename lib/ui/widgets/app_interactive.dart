// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Shashwat Kushwaha

import 'package:flutter/material.dart';

/// Shared hover/pressed/cursor wrapper for clickable rows and cards across
/// the app. Uses [InkWell.hoverDuration] (120 ms) so hover fades smoothly on
/// the ink layer without rebuilding list items or shifting layout.
class AppInteractive extends StatelessWidget {
  const AppInteractive({
    super.key,
    required this.child,
    this.onTap,
    this.onSecondaryTapDown,
    this.onLongPress,
    this.borderRadius,
    this.isPlaying = false,
    this.backgroundColor,
  });

  final Widget child;
  final VoidCallback? onTap;
  final GestureTapDownCallback? onSecondaryTapDown;
  final VoidCallback? onLongPress;
  final BorderRadius? borderRadius;
  final bool isPlaying;
  final Color? backgroundColor;

  static const Duration hoverFadeDuration = Duration(milliseconds: 120);

  static Color hoverOverlay(ColorScheme cs) =>
      cs.onSurface.withValues(alpha: 0.06);

  static Color pressedOverlay(ColorScheme cs) =>
      cs.onSurface.withValues(alpha: 0.11);

  static Color playingBackground(ColorScheme cs) =>
      cs.primary.withValues(alpha: 0.12);

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final bg = isPlaying
        ? playingBackground(cs)
        : (backgroundColor ?? Colors.transparent);

    return Material(
      color: bg,
      borderRadius: borderRadius,
      clipBehavior: borderRadius != null ? Clip.antiAlias : Clip.none,
      child: InkWell(
        onTap: onTap,
        onSecondaryTapDown: onSecondaryTapDown,
        onLongPress: onLongPress,
        borderRadius: borderRadius,
        mouseCursor: onTap != null || onSecondaryTapDown != null
            ? SystemMouseCursors.click
            : SystemMouseCursors.basic,
        hoverDuration: hoverFadeDuration,
        hoverColor: hoverOverlay(cs),
        highlightColor: pressedOverlay(cs),
        splashColor: pressedOverlay(cs),
        child: child,
      ),
    );
  }
}
