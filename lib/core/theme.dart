// SPDX-License-Identifier: GPL-3.0-only
// Copyright 2026 Shashwat Kushwaha

import 'package:flutter/material.dart';

/// Centralised Material 3 theme builder for Shash Music.
class ShashMusicTheme {
  ShashMusicTheme._();

  /// Default accent colour – a soft periwinkle.
  static const Color defaultAccent = Color(0xFFC2C1FF);

  /// Default dark background.
  static const Color darkBackground = Color(0xFF141318);

  /// Builds a [ThemeData] using Material 3 seed‑based colour scheme.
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
