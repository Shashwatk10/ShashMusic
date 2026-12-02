// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Shashwat Kushwaha

import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:mesh_gradient/mesh_gradient.dart';
import 'package:provider/provider.dart';
import 'package:window_manager/window_manager.dart';

import 'package:shash_music/services/palette_service.dart';
import 'package:shash_music/services/settings_service.dart';
import 'package:shash_music/ui/widgets/miniplayer_dialog.dart';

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

  Timer? _paletteDebounce;
  int _paletteGen = 0;
  List<Color> _currPalette = PaletteService.defaultPalette;
  List<Color> _fromMesh =
      PaletteService.meshColorsFrom(PaletteService.defaultPalette);
  List<Color> _currMesh =
      PaletteService.meshColorsFrom(PaletteService.defaultPalette);

  List<Color> _displayedMeshColors() {
    final t = Curves.easeInOut.transform(_fadeController.value);
    return List<Color>.generate(
      4,
      (i) => Color.lerp(_fromMesh[i], _currMesh[i], t) ?? _currMesh[i],
      growable: false,
    );
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    windowManager.addListener(this);
    MiniplayerDialog.isOpen.addListener(_syncController);
    _meshController = AnimatedMeshGradientController();
    _fadeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 750),
      value: 1.0,
    );
    final cached = PaletteService.getCachedPalette(widget.coverPath);
    if (cached != null) {
      _currPalette = cached;
      final mesh = PaletteService.meshColorsFrom(cached);
      _fromMesh = mesh;
      _currMesh = mesh;
    } else {
      _updatePalette(widget.coverPath);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _tickerEnabled = TickerMode.valuesOf(context).enabled;
    _syncController();
  }

  Future<void> _updatePalette(String? coverPath) async {
    final gen = ++_paletteGen;
    final next = await PaletteService.extractPalette(coverPath);
    if (!mounted || gen != _paletteGen) return;
    final nextMesh = PaletteService.meshColorsFrom(next);
    final current = _displayedMeshColors();
    setState(() {
      _fromMesh = current;
      _currPalette = next;
      _currMesh = nextMesh;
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
        !MiniplayerDialog.isOpen.value &&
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
      _paletteDebounce?.cancel();
      final nextCover = widget.coverPath;
      _paletteDebounce = Timer(const Duration(milliseconds: 150), () {
        if (mounted) _updatePalette(nextCover);
      });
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
    _paletteDebounce?.cancel();
    MiniplayerDialog.isOpen.removeListener(_syncController);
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

    final showImage = widget.mode == NowPlayingBgMode.image &&
        widget.userImagePath != null &&
        File(widget.userImagePath!).existsSync();
    final showGradient = widget.mode == NowPlayingBgMode.gradient ||
        (widget.mode == NowPlayingBgMode.image && !showImage);

    return Stack(
      fit: StackFit.expand,
      children: [
        Offstage(
          offstage: widget.mode != NowPlayingBgMode.fluid,
          child: RepaintBoundary(
            child: AnimatedBuilder(
              animation: _fadeController,
              builder: (context, _) {
                return AnimatedMeshGradient(
                  key: const ValueKey('fluid_mesh'),
                  colors: _displayedMeshColors(),
                  options: AnimatedMeshGradientOptions(),
                  controller: _meshController,
                );
              },
            ),
          ),
        ),
        if (showGradient)
          ColoredBox(
            color: Color.lerp(_currPalette[0], Colors.black, 0.42)!,
          ),
        if (showImage) ...[
          Image.file(
            File(widget.userImagePath!),
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => const SizedBox.shrink(),
          ),
          Container(color: Colors.black.withValues(alpha: 0.45)),
        ],
      ],
    );
  }
}
