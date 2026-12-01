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

  /// Returns global bounds for [context]'s render box, if available.
  static Rect? globalBoundsOf(BuildContext context) {
    final ro = context.findRenderObject();
    if (ro is! RenderBox || !ro.hasSize) return null;
    final offset = ro.localToGlobal(Offset.zero);
    return offset & ro.size;
  }

  /// Container-transform route expanding from [sourceRect] into the destination
  /// page and shrinking back on pop.
  static Route<T> containerTransformRoute<T>(
    BuildContext context, {
    required WidgetBuilder builder,
    Rect? sourceRect,
  }) {
    final dur = duration(context, baseMs: 360);
    if (dur == Duration.zero || sourceRect == null || sourceRect.isEmpty) {
      return MaterialPageRoute<T>(builder: builder);
    }
    return PageRouteBuilder<T>(
      transitionDuration: dur,
      reverseTransitionDuration: dur,
      pageBuilder: (ctx, _, _) => builder(ctx),
      transitionsBuilder: (ctx, animation, _, child) {
        final curved = CurvedAnimation(
          parent: animation,
          curve: standard,
          reverseCurve: accelerate,
        );
        return LayoutBuilder(
          builder: (_, constraints) {
            final full = Offset.zero & constraints.biggest;
            final rect = Rect.lerp(sourceRect, full, curved.value) ?? full;
            final radius = (1.0 - curved.value) * 14.0;
            return Stack(
              children: [
                Positioned.fromRect(
                  rect: rect,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(radius),
                    child: OverflowBox(
                      maxWidth: full.width,
                      maxHeight: full.height,
                      alignment: Alignment.topCenter,
                      child: FadeTransition(
                        opacity: CurvedAnimation(
                          parent: animation,
                          curve: const Interval(0.15, 0.85),
                        ),
                        child: child,
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }
}
