// SPDX-License-Identifier: GPL-3.0-only
// Copyright 2026 Shashwat Kushwaha

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:provider/provider.dart';

import 'package:shash_music/services/settings_service.dart';

/// Central motion / animation configuration for Shash Music.
///
/// All durations are scaled by the user's animation‑speed preference and
/// automatically collapse to [Duration.zero] when platform or user settings
/// disable animations.
class AppMotion {
  AppMotion._();

  // ── Standard curves ───────────────────────────────────────────────────
  static const Curve standard = Curves.easeInOutCubicEmphasized;
  static const Curve decelerate = Curves.easeOutCubic;
  static const Curve accelerate = Curves.easeInCubic;

  // ── Default spring ────────────────────────────────────────────────────
  static const SpringDescription defaultSpring = SpringDescription(
    mass: 1,
    stiffness: 500,
    damping: 30,
  );

  /// Returns a [Duration] of [baseMs] milliseconds scaled by the user's
  /// animation speed factor.
  ///
  /// Returns [Duration.zero] when animations are globally disabled (either by
  /// the platform via [MediaQueryData.disableAnimations] or by the user's
  /// preference).
  static Duration duration(
    BuildContext context, {
    int baseMs = 300,
  }) {
    final mq = MediaQuery.of(context);
    final settings = context.read<SettingsService>();

    if (mq.disableAnimations || !settings.enableAnimations) {
      return Duration.zero;
    }

    final scale = settings.animationSpeed;
    return Duration(milliseconds: (baseMs * scale).round());
  }
}
