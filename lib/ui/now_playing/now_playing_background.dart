// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Shashwat Kushwaha

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:provider/provider.dart';
import 'package:window_manager/window_manager.dart';

import 'package:shash_music/services/palette_service.dart';
import 'package:shash_music/services/settings_service.dart';

enum NowPlayingBgMode { fluid, gradient, image }

/// Renders the Now Playing background (Fluid shader, Calm gradient, or User
/// image) with smooth ~800 ms cross-fades on track change.
class NowPlayingBackground extends StatefulWidget {
  const NowPlayingBackground({
    super.key,
    required this.coverPath,
    required this.mode,
    this.userImagePath,
  });

  final String? coverPath;
  final NowPlayingBgMode mode;
  final String? userImagePath;

  static ui.FragmentProgram? _cachedProgram;

  /// Pre-compiles the fluid shader at startup so opening Now Playing has zero
  /// shader compilation hitch.
  static Future<void> warmUp() async {
    if (_cachedProgram != null) return;
    try {
      _cachedProgram =
          await ui.FragmentProgram.fromAsset('shaders/fluid_bg.frag');
    } catch (_) {}
  }

  @override
  State<NowPlayingBackground> createState() => _NowPlayingBackgroundState();
}

class _NowPlayingBackgroundState extends State<NowPlayingBackground>
    with TickerProviderStateMixin, WidgetsBindingObserver, WindowListener {
  ui.FragmentShader? _shader;
  late final Ticker _ticker;
  late final AnimationController _mixController;

  double _timeSeconds = 0;
  Duration _lastElapsed = Duration.zero;
  bool _appActive = true;
  bool _minimized = false;

  List<Color> _prevPalette = PaletteService.defaultPalette;
  List<Color> _currPalette = PaletteService.defaultPalette;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    windowManager.addListener(this);
    _mixController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
      value: 1.0,
    );
    _ticker = createTicker(_onTick)..start();
    if (NowPlayingBackground._cachedProgram != null) {
      _shader = NowPlayingBackground._cachedProgram!.fragmentShader();
    } else {
      _loadShader();
    }
    _updatePalette(widget.coverPath);
  }

  Future<void> _loadShader() async {
    try {
      await NowPlayingBackground.warmUp();
      final program = NowPlayingBackground._cachedProgram;
      if (mounted && program != null) {
        setState(() {
          _shader = program.fragmentShader();
        });
      }
    } catch (_) {
      // Fallback to gradient if shader fails to load in tests/software renderer.
    }
  }

  Future<void> _updatePalette(String? coverPath) async {
    final next = await PaletteService.extractPalette(coverPath);
    if (!mounted) return;
    setState(() {
      _prevPalette = _currPalette;
      _currPalette = next;
    });
    _mixController.forward(from: 0.0);
  }

  void _onTick(Duration elapsed) {
    if (!_appActive ||
        _minimized ||
        widget.mode != NowPlayingBgMode.fluid ||
        !TickerMode.valuesOf(context).enabled) {
      _lastElapsed = elapsed;
      return;
    }
    final animationsEnabled = context.read<SettingsService>().enableAnimations &&
        !(MediaQuery.maybeDisableAnimationsOf(context) ?? false);
    if (!animationsEnabled) {
      _lastElapsed = elapsed;
      return;
    }

    final dt = (elapsed - _lastElapsed).inMicroseconds / 1e6;
    _lastElapsed = elapsed;
    if (dt > 0 && dt < 0.25) {
      setState(() => _timeSeconds += dt);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _appActive = state == AppLifecycleState.resumed;
  }

  @override
  void didUpdateWidget(covariant NowPlayingBackground oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.coverPath != oldWidget.coverPath) {
      _updatePalette(widget.coverPath);
    }
  }

  @override
  void onWindowMinimize() {
    _minimized = true;
  }

  @override
  void onWindowRestore() {
    _minimized = false;
  }

  @override
  void dispose() {
    windowManager.removeListener(this);
    WidgetsBinding.instance.removeObserver(this);
    _ticker.dispose();
    _mixController.dispose();
    _shader?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.mode == NowPlayingBgMode.image &&
        widget.userImagePath != null &&
        File(widget.userImagePath!).existsSync()) {
      return Stack(
        fit: StackFit.expand,
        children: [
          Image.file(
            File(widget.userImagePath!),
            fit: BoxFit.cover,
          ),
          Container(color: Colors.black.withValues(alpha: 0.45)),
        ],
      );
    }

    if (widget.mode == NowPlayingBgMode.gradient || _shader == null) {
      final solid = Color.lerp(_currPalette[0], Colors.black, 0.42)!;
      return ColoredBox(color: solid);
    }

    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _mixController,
        builder: (context, _) {
          return CustomPaint(
            painter: _FluidShaderPainter(
              shader: _shader!,
              time: _timeSeconds,
              mix: Curves.easeInOut.transform(_mixController.value),
              curr: _currPalette,
              prev: _prevPalette,
            ),
            size: Size.infinite,
          );
        },
      ),
    );
  }
}

class _FluidShaderPainter extends CustomPainter {
  _FluidShaderPainter({
    required this.shader,
    required this.time,
    required this.mix,
    required this.curr,
    required this.prev,
  });

  final ui.FragmentShader shader;
  final double time;
  final double mix;
  final List<Color> curr;
  final List<Color> prev;

  @override
  void paint(Canvas canvas, Size size) {
    var idx = 0;
    shader.setFloat(idx++, size.width);
    shader.setFloat(idx++, size.height);
    shader.setFloat(idx++, time);
    shader.setFloat(idx++, mix);

    for (final c in curr) {
      shader.setFloat(idx++, c.r);
      shader.setFloat(idx++, c.g);
      shader.setFloat(idx++, c.b);
    }
    for (final p in prev) {
      shader.setFloat(idx++, p.r);
      shader.setFloat(idx++, p.g);
      shader.setFloat(idx++, p.b);
    }

    canvas.drawRect(
      Offset.zero & size,
      Paint()..shader = shader,
    );
  }

  @override
  bool shouldRepaint(covariant _FluidShaderPainter old) =>
      old.time != time ||
      old.mix != mix ||
      old.curr != curr ||
      old.prev != prev;
}
