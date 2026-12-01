// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Shashwat Kushwaha

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:mesh_gradient/mesh_gradient.dart';
import 'package:provider/provider.dart';
import 'package:window_manager/window_manager.dart';

import 'package:shash_music/services/palette_service.dart';
import 'package:shash_music/services/settings_service.dart';

enum NowPlayingBgMode { fluid, gradient, image }

/// Renders the Now Playing background (AnimatedMeshGradient fluid mode,
/// static solid color mode, or user image) with smooth cross-fades on track
/// change and automatic pause when hidden or minimized.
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

  @override
  State<NowPlayingBackground> createState() => _NowPlayingBackgroundState();
}

class _NowPlayingBackgroundState extends State<NowPlayingBackground>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver, WindowListener {
  late final AnimatedMeshGradientController _meshController;
  late final AnimationController _fadeController;

  bool _appActive = true;
  bool _minimized = false;
  bool _tickerEnabled = true;

  List<Color> _currPalette = PaletteService.defaultPalette;
  List<Color> _currMesh =
      PaletteService.meshColorsFrom(PaletteService.defaultPalette);
  List<Color>? _oldMesh;
  int _layerVersion = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    windowManager.addListener(this);
    _meshController = AnimatedMeshGradientController();
    _fadeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 750),
      value: 1.0,
    )..addStatusListener((status) {
        if (status == AnimationStatus.completed && _oldMesh != null && mounted) {
          setState(() => _oldMesh = null);
        }
      });
    _updatePalette(widget.coverPath);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _tickerEnabled = TickerMode.valuesOf(context).enabled;
    _syncController();
  }

  Future<void> _updatePalette(String? coverPath) async {
    final next = await PaletteService.extractPalette(coverPath);
    if (!mounted) return;
    final nextMesh = PaletteService.meshColorsFrom(next);
    setState(() {
      _oldMesh = _currMesh;
      _currPalette = next;
      _currMesh = nextMesh;
      _layerVersion++;
    });
    _fadeController.forward(from: 0.0);
  }

  void _syncController() {
    final animationsEnabled =
        context.read<SettingsService>().enableAnimations &&
            !(MediaQuery.maybeDisableAnimationsOf(context) ?? false);
    final shouldRun = widget.mode == NowPlayingBgMode.fluid &&
        _appActive &&
        !_minimized &&
        _tickerEnabled &&
        animationsEnabled;
    if (shouldRun) {
      if (!_meshController.isAnimating.value) {
        _meshController.start();
      }
    } else {
      if (_meshController.isAnimating.value) {
        _meshController.stop();
      }
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _appActive = state == AppLifecycleState.resumed;
    _syncController();
  }

  @override
  void didUpdateWidget(covariant NowPlayingBackground oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.coverPath != oldWidget.coverPath) {
      _updatePalette(widget.coverPath);
    }
    if (widget.mode != oldWidget.mode) {
      _syncController();
    }
  }

  @override
  void onWindowMinimize() {
    _minimized = true;
    _syncController();
  }

  @override
  void onWindowRestore() {
    _minimized = false;
    _syncController();
  }

  @override
  void dispose() {
    windowManager.removeListener(this);
    WidgetsBinding.instance.removeObserver(this);
    _fadeController.dispose();
    _meshController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    context.watch<SettingsService>().enableAnimations;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _syncController();
    });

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

    if (widget.mode == NowPlayingBgMode.gradient) {
      final solid = Color.lerp(_currPalette[0], Colors.black, 0.42)!;
      return ColoredBox(color: solid);
    }

    return RepaintBoundary(
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (_oldMesh != null)
            AnimatedMeshGradient(
              key: ValueKey('old_${_layerVersion - 1}'),
              colors: _oldMesh!,
              options: AnimatedMeshGradientOptions(),
              seed: 1.0,
            ),
          FadeTransition(
            opacity: CurvedAnimation(
              parent: _fadeController,
              curve: Curves.easeInOut,
            ),
            child: AnimatedMeshGradient(
              key: ValueKey('curr_$_layerVersion'),
              colors: _currMesh,
              options: AnimatedMeshGradientOptions(),
              controller: _meshController,
            ),
          ),
        ],
      ),
    );
  }
}
