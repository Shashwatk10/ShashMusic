// SPDX-License-Identifier: GPL-3.0-only
// Copyright 2026 Shashwat Kushwaha

import 'package:flutter/material.dart';

/// Centralised Adaptive theme builder for Shash Music.
class ShashMusicTheme {
  ShashMusicTheme._();

  /// Default accent colour – a soft sage green.
  static const Color defaultAccent = Color(0xFF7FBF8A);

  /// Default dark background.
  static const Color darkBackground = Color(0xFF141318);

  /// Builds a [ThemeData] using Adaptive seed-based colour scheme.
  static ThemeData build({
    Color accentColor = defaultAccent,
    Brightness brightness = Brightness.dark,
    bool amoledBlack = false,
  }) {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: accentColor,
      brightness: brightness,
    );

    final effectiveColorScheme = amoledBlack && brightness == Brightness.dark
        ? colorScheme.copyWith(
            surface: Colors.black,
            onSurface: Colors.white,
          )
        : brightness == Brightness.dark
            ? colorScheme.copyWith(surface: darkBackground)
            : colorScheme;

    return ThemeData(
      useMaterial3: true,
      colorScheme: effectiveColorScheme,
      splashFactory: InkSparkle.splashFactory,
      hoverColor: effectiveColorScheme.onSurface.withValues(alpha: 0.06),
      highlightColor: effectiveColorScheme.onSurface.withValues(alpha: 0.11),
      splashColor: effectiveColorScheme.onSurface.withValues(alpha: 0.11),
      iconButtonTheme: IconButtonThemeData(
        style: ButtonStyle(
          mouseCursor: const WidgetStatePropertyAll(SystemMouseCursors.click),
          overlayColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.pressed)) {
              return effectiveColorScheme.onSurface.withValues(alpha: 0.12);
            }
            if (states.contains(WidgetState.hovered)) {
              return effectiveColorScheme.onSurface.withValues(alpha: 0.07);
            }
            return null;
          }),
        ),
      ),
      listTileTheme: ListTileThemeData(
        mouseCursor: const WidgetStatePropertyAll(SystemMouseCursors.click),
      ),
      cardTheme: const CardThemeData(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(12)),
        ),
      ),
      tooltipTheme: const TooltipThemeData(
        waitDuration: Duration(milliseconds: 500),
      ),
      scaffoldBackgroundColor: effectiveColorScheme.surface,
    );
  }
}
