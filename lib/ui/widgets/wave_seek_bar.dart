// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Shashwat Kushwaha

import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shash_music/core/motion.dart';
import 'package:shash_music/services/settings_service.dart';

/// Shared seek bar widget used by both [BottomPlayBar] and [NowPlayingScreen].
///
/// Renders an animated sine wave for the played portion while playing,
/// flattening smoothly to a straight line when paused, and a thin translucent
/// line for the remaining duration.
class WaveSeekBar extends StatefulWidget {
  const WaveSeekBar({
    super.key,
    required this.position,
    required this.duration,
    required this.isPlaying,
    required this.onSeek,
    this.activeColor,
    this.inactiveColor,
    this.textStyle,
    this.waveAmplitude = 3.2,
    this.waveFrequency = 0.14,
  });

  final Duration position;
  final Duration duration;
  final bool isPlaying;
  final ValueChanged<Duration> onSeek;
  final Color? activeColor;
  final Color? inactiveColor;
  final TextStyle? textStyle;
  final double waveAmplitude;
  final double waveFrequency;

  @override
  State<WaveSeekBar> createState() => _WaveSeekBarState();
}

class _WaveSeekBarState extends State<WaveSeekBar>
    with TickerProviderStateMixin {
  late final AnimationController _phaseController;
  late final AnimationController _ampController;
  double? _dragFraction;

  @override
  void initState() {
    super.initState();
    _phaseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    );
    _ampController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 240),
      value: widget.isPlaying ? 1.0 : 0.0,
    );
    if (widget.isPlaying) {
      _phaseController.repeat();
    }
  }

  @override
  void didUpdateWidget(covariant WaveSeekBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isPlaying != oldWidget.isPlaying) {
      if (widget.isPlaying) {
        _phaseController.repeat();
        _ampController.animateTo(
          1.0,
          duration: AppMotion.duration(context, baseMs: 240),
          curve: AppMotion.decelerate,
        );
      } else {
        _ampController
            .animateTo(
          0.0,
          duration: AppMotion.duration(context, baseMs: 240),
          curve: AppMotion.accelerate,
        )
            .then((_) {
          if (mounted && !widget.isPlaying) {
            _phaseController.stop();
          }
        });
      }
    }
  }

  @override
  void dispose() {
    _phaseController.dispose();
    _ampController.dispose();
    super.dispose();
  }

  String _formatDuration(Duration d) {
    final hours = d.inHours;
    final minutes = d.inMinutes.remainder(60);
    final seconds = d.inSeconds.remainder(60);
    if (hours > 0) {
      return '$hours:${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
    }
    return '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  }

  void _handlePointer(Offset localPosition, double width) {
    if (width <= 0) return;
    final fraction = (localPosition.dx / width).clamp(0.0, 1.0);
    setState(() => _dragFraction = fraction);
  }

  void _commitSeek() {
    if (_dragFraction == null) return;
    final totalMs = widget.duration.inMilliseconds;
    if (totalMs > 0) {
      widget.onSeek(
        Duration(milliseconds: (_dragFraction! * totalMs).round()),
      );
    }
    setState(() => _dragFraction = null);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final animationsEnabled = context.watch<SettingsService>().enableAnimations &&
        !(MediaQuery.maybeDisableAnimationsOf(context) ?? false);

    final activeColor = widget.activeColor ?? colorScheme.primary;
    final inactiveColor =
        widget.inactiveColor ?? colorScheme.onSurface.withValues(alpha: 0.28);

    final totalMs = widget.duration.inMilliseconds;
    final currentMs = widget.position.inMilliseconds;
    final fraction = _dragFraction ??
        (totalMs > 0 ? (currentMs / totalMs).clamp(0.0, 1.0) : 0.0);

    final displayedPosition = _dragFraction != null && totalMs > 0
        ? Duration(milliseconds: (_dragFraction! * totalMs).round())
        : widget.position;

    final labelStyle = widget.textStyle ??
        theme.textTheme.labelSmall?.copyWith(
          fontSize: 11,
          fontFeatures: const [FontFeature.tabularFigures()],
        );

    return Row(
      children: [
        Text(_formatDuration(displayedPosition), style: labelStyle),
        const SizedBox(width: 10),
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final width = constraints.maxWidth;
              return GestureDetector(
                behavior: HitTestBehavior.opaque,
                onHorizontalDragStart: (d) =>
                    _handlePointer(d.localPosition, width),
                onHorizontalDragUpdate: (d) =>
                    _handlePointer(d.localPosition, width),
                onHorizontalDragEnd: (_) => _commitSeek(),
                onTapDown: (d) => _handlePointer(d.localPosition, width),
                onTapUp: (_) => _commitSeek(),
                child: SizedBox(
                  height: 24,
                  child: AnimatedBuilder(
                    animation:
                        Listenable.merge([_phaseController, _ampController]),
                    builder: (context, _) {
                      final effectiveAmp = animationsEnabled
                          ? widget.waveAmplitude * _ampController.value
                          : 0.0;
                      return CustomPaint(
                        painter: _WaveSeekPainter(
                          fraction: fraction,
                          phase: _phaseController.value * 2 * math.pi,
                          amplitude: effectiveAmp,
                          frequency: widget.waveFrequency,
                          activeColor: activeColor,
                          inactiveColor: inactiveColor,
                        ),
                      );
                    },
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(width: 10),
        Text(_formatDuration(widget.duration), style: labelStyle),
      ],
    );
  }
}

class _WaveSeekPainter extends CustomPainter {
  _WaveSeekPainter({
    required this.fraction,
    required this.phase,
    required this.amplitude,
    required this.frequency,
    required this.activeColor,
    required this.inactiveColor,
  });

  final double fraction;
  final double phase;
  final double amplitude;
  final double frequency;
  final Color activeColor;
  final Color inactiveColor;

  @override
  void paint(Canvas canvas, Size size) {
    final centerY = size.height / 2;
    final thumbX = (size.width * fraction).clamp(0.0, size.width);

    // Inactive straight remainder.
    final inactivePaint = Paint()
      ..color = inactiveColor
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    if (thumbX < size.width) {
      canvas.drawLine(
        Offset(thumbX, centerY),
        Offset(size.width, centerY),
        inactivePaint,
      );
    }

    // Active sine wave (or flat line when amplitude == 0).
    final activePaint = Paint()
      ..color = activeColor
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    if (thumbX > 0.5) {
      if (amplitude < 0.05) {
        canvas.drawLine(
          Offset(0, centerY),
          Offset(thumbX, centerY),
          activePaint,
        );
      } else {
        final path = Path();
        const step = 2.0;
        for (double x = 0; x <= thumbX; x += step) {
          // Taper wave smoothly at ends so it meets 0 and thumb cleanly.
          final edgeTaper = math.min(1.0, (thumbX - x) / 8.0);
          final y = centerY +
              math.sin(x * frequency - phase) * amplitude * edgeTaper;
          if (x == 0) {
            path.moveTo(x, y);
          } else {
            path.lineTo(x, y);
          }
        }
        path.lineTo(thumbX, centerY);
        canvas.drawPath(path, activePaint);
      }
    }

    // Rounded vertical bar thumb (matches reference).
    final thumbPaint = Paint()
      ..color = activeColor
      ..style = PaintingStyle.fill;
    final thumbRect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(thumbX, centerY), width: 4, height: 16),
      const Radius.circular(2),
    );
    canvas.drawRRect(thumbRect, thumbPaint);
  }

  @override
  bool shouldRepaint(covariant _WaveSeekPainter old) {
    return old.fraction != fraction ||
        old.phase != phase ||
        old.amplitude != amplitude ||
        old.activeColor != activeColor ||
        old.inactiveColor != inactiveColor;
  }
}
