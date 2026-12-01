// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Shashwat Kushwaha

import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';

/// Centered "liquid glass" dialog announcing the upcoming Miniplayer.
class MiniplayerDialog {
  MiniplayerDialog._();

  /// Key attached to the root [RepaintBoundary] in [ShashMusicApp].
  static final GlobalKey captureKey = GlobalKey(debugLabel: 'appCapture');

  /// True while the miniplayer glass overlay is visible so background
  /// animations pause to keep the static backdrop snapshot consistent.
  static final ValueNotifier<bool> isOpen = ValueNotifier<bool>(false);

  static Future<void> show(BuildContext context) async {
    if (isOpen.value) return;

    final dpr = View.of(context).devicePixelRatio;
    ui.Image? snapshot;
    try {
      final boundary =
          captureKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary != null && boundary.hasSize) {
        snapshot = await boundary.toImage(pixelRatio: dpr);
      }
    } catch (_) {
      snapshot = null;
    }

    ui.FragmentShader? shader;
    if (snapshot != null) {
      try {
        final program =
            await ui.FragmentProgram.fromAsset('shaders/liquid_glass.frag');
        shader = program.fragmentShader();
      } catch (_) {
        shader = null;
      }
    }

    if (!context.mounted) {
      shader?.dispose();
      snapshot?.dispose();
      return;
    }

    isOpen.value = true;
    var pushed = false;
    try {
      pushed = true;
      await Navigator.of(context).push<void>(
        PageRouteBuilder<void>(
          opaque: false,
          barrierDismissible: true,
          barrierLabel: 'Close miniplayer notice',
          transitionDuration: const Duration(milliseconds: 320),
          reverseTransitionDuration: const Duration(milliseconds: 180),
          pageBuilder: (ctx, animation, _) => _LiquidGlassOverlay(
            snapshot: snapshot,
            shader: shader,
            dpr: dpr,
            routeAnimation: animation,
          ),
        ),
      );
    } finally {
      isOpen.value = false;
      if (!pushed) {
        shader?.dispose();
        snapshot?.dispose();
      }
    }
  }
}

class _LiquidGlassOverlay extends StatefulWidget {
  const _LiquidGlassOverlay({
    required this.snapshot,
    required this.shader,
    required this.dpr,
    required this.routeAnimation,
  });

  final ui.Image? snapshot;
  final ui.FragmentShader? shader;
  final double dpr;
  final Animation<double> routeAnimation;

  @override
  State<_LiquidGlassOverlay> createState() => _LiquidGlassOverlayState();
}

class _LiquidGlassOverlayState extends State<_LiquidGlassOverlay>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _springController;
  Size? _initialSize;
  bool _closing = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _springController = AnimationController.unbounded(vsync: this, value: 0.90);
    _springController.animateWith(
      SpringSimulation(
        const SpringDescription(mass: 1.0, stiffness: 320.0, damping: 24.0),
        0.90,
        1.0,
        0.0,
      ),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final size = MediaQuery.sizeOf(context);
    _initialSize ??= size;
  }

  @override
  void didChangeMetrics() {
    super.didChangeMetrics();
    if (!mounted || _closing) return;
    final view = View.of(context);
    final logicalSize = view.physicalSize / view.devicePixelRatio;
    if (_initialSize != null &&
        ((logicalSize.width - _initialSize!.width).abs() > 1.0 ||
            (logicalSize.height - _initialSize!.height).abs() > 1.0)) {
      _close();
    }
  }

  void _close() {
    if (_closing || !mounted) return;
    _closing = true;
    Navigator.of(context).pop();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _springController.dispose();
    final shader = widget.shader;
    final snapshot = widget.snapshot;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      shader?.dispose();
      snapshot?.dispose();
    });
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final cardWidth = (size.width - 32).clamp(220.0, 360.0);
    final cardHeight = (size.height - 32).clamp(140.0, 190.0);
    final hasShader = widget.snapshot != null && widget.shader != null;

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): _close,
      },
      child: Focus(
        autofocus: true,
        child: Material(
          type: MaterialType.transparency,
          child: AnimatedBuilder(
            animation: Listenable.merge([widget.routeAnimation, _springController]),
            builder: (context, child) {
              final fade =
                  Curves.easeOutCubic.transform(widget.routeAnimation.value);
              final scale = _springController.value.clamp(0.85, 1.06);

              return Stack(
                fit: StackFit.expand,
                children: [
                  // Backdrop: blurred & dimmed snapshot (or fallback blur) + tap-to-close.
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: _close,
                    child: Opacity(
                      opacity: fade,
                      child: widget.snapshot != null
                          ? Stack(
                              fit: StackFit.expand,
                              children: [
                                ImageFiltered(
                                  imageFilter: ui.ImageFilter.blur(
                                    sigmaX: 16.0,
                                    sigmaY: 16.0,
                                  ),
                                  child: RawImage(
                                    image: widget.snapshot,
                                    fit: BoxFit.cover,
                                  ),
                                ),
                                Container(
                                  color: Colors.black.withValues(alpha: 0.18),
                                ),
                              ],
                            )
                          : BackdropFilter(
                              filter: ui.ImageFilter.blur(
                                sigmaX: 16.0 * fade,
                                sigmaY: 16.0 * fade,
                              ),
                              child: Container(
                                color: Colors.black.withValues(alpha: 0.28),
                              ),
                            ),
                    ),
                  ),

                  // Liquid Glass shader layer (or frosted fallback card).
                  if (hasShader)
                    IgnorePointer(
                      child: Opacity(
                        opacity: fade,
                        child: CustomPaint(
                          size: size,
                          painter: _LiquidGlassPainter(
                            shader: widget.shader!,
                            snapshot: widget.snapshot!,
                            cardSize: Size(cardWidth * scale, cardHeight * scale),
                            radius: 26.0 * scale,
                            dpr: widget.dpr,
                          ),
                        ),
                      ),
                    )
                  else
                    Center(
                      child: Opacity(
                        opacity: fade,
                        child: Transform.scale(
                          scale: scale,
                          child: _FrostedFallbackCard(
                            width: cardWidth,
                            height: cardHeight,
                          ),
                        ),
                      ),
                    ),

                  // Centered text content (tapping inside does not dismiss).
                  Center(
                    child: GestureDetector(
                      onTap: () {},
                      child: Opacity(
                        opacity: fade,
                        child: Transform.scale(
                          scale: scale,
                          child: SizedBox(
                            width: cardWidth,
                            height: cardHeight,
                            child: const _MiniplayerCardContent(),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _LiquidGlassPainter extends CustomPainter {
  _LiquidGlassPainter({
    required this.shader,
    required this.snapshot,
    required this.cardSize,
    required this.radius,
    required this.dpr,
  });

  final ui.FragmentShader shader;
  final ui.Image snapshot;
  final Size cardSize;
  final double radius;
  final double dpr;

  @override
  void paint(Canvas canvas, Size size) {
    // Uniforms: uSize(0,1), uCentre(2,3), uHalf(4,5), uRadius(6), uScale(7), uBg(sampler 0)
    // FlutterFragCoord().xy is already in logical pixels, so uScale must be 1.0.
    shader
      ..setFloat(0, size.width)
      ..setFloat(1, size.height)
      ..setFloat(2, size.width * 0.5)
      ..setFloat(3, size.height * 0.5)
      ..setFloat(4, cardSize.width * 0.5)
      ..setFloat(5, cardSize.height * 0.5)
      ..setFloat(6, radius)
      ..setFloat(7, 1.0)
      ..setImageSampler(0, snapshot);

    canvas.drawRect(
      Offset.zero & size,
      Paint()..shader = shader,
    );
  }

  @override
  bool shouldRepaint(covariant _LiquidGlassPainter oldDelegate) {
    return oldDelegate.cardSize != cardSize ||
        oldDelegate.radius != radius ||
        oldDelegate.dpr != dpr ||
        oldDelegate.snapshot != snapshot;
  }
}

class _FrostedFallbackCard extends StatelessWidget {
  const _FrostedFallbackCard({
    required this.width,
    required this.height,
  });

  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(26),
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: 20, sigmaY: 20),
        child: Container(
          width: width,
          height: height,
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(26),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.35),
              width: 1.2,
            ),
          ),
        ),
      ),
    );
  }
}

class _MiniplayerCardContent extends StatelessWidget {
  const _MiniplayerCardContent();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'Miniplayer',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.white,
              fontSize: 22,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.2,
              shadows: [
                Shadow(
                  color: Colors.black.withValues(alpha: 0.35),
                  blurRadius: 8,
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'Coming in a future update',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.88),
              fontSize: 14,
              fontWeight: FontWeight.w400,
              shadows: [
                Shadow(
                  color: Colors.black.withValues(alpha: 0.3),
                  blurRadius: 6,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
