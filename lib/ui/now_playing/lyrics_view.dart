// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Shashwat Kushwaha

import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:shash_music/core/motion.dart';
import 'package:shash_music/data/models/lyric_line.dart';
import 'package:shash_music/services/font_service.dart';
import 'package:shash_music/services/settings_service.dart';

/// Displays timed or plain lyrics inside a bounded area on [NowPlayingScreen].
class LyricsView extends StatefulWidget {
  const LyricsView({
    super.key,
    required this.lyrics,
    required this.position,
    required this.offset,
    required this.onSeek,
  });

  final TrackLyrics? lyrics;
  final Duration position;
  final Duration offset;
  final ValueChanged<Duration> onSeek;

  @override
  State<LyricsView> createState() => _LyricsViewState();
}

class _LyricsViewState extends State<LyricsView> {
  final ScrollController _scrollController = ScrollController();
  final Map<int, GlobalKey> _lineKeys = {};
  int _activeIndex = -1;
  String? _resolvedFontFamily;
  String? _loadingFontName;
  Size? _lastViewportSize;

  /// Discrete cached blur filters so [ImageFiltered] never reallocates
  /// [ui.ImageFilter] objects across frames.
  static final Map<int, ui.ImageFilter> _blurCache = {
    1: ui.ImageFilter.blur(sigmaX: 0.9, sigmaY: 0.9),
    2: ui.ImageFilter.blur(sigmaX: 1.5, sigmaY: 1.5),
    3: ui.ImageFilter.blur(sigmaX: 2.1, sigmaY: 2.1),
    4: ui.ImageFilter.blur(sigmaX: 2.6, sigmaY: 2.6),
  };

  void _ensureFont(String fontName) {
    if (fontName == 'Default' || fontName.isEmpty) {
      _resolvedFontFamily = null;
      return;
    }
    if (_loadingFontName == fontName) return;
    _loadingFontName = fontName;
    SystemFontService.ensureFontLoaded(fontName).then((loaded) {
      if (!mounted || _loadingFontName != fontName) return;
      if (_resolvedFontFamily != loaded) {
        setState(() => _resolvedFontFamily = loaded);
      }
    });
  }

  @override
  void initState() {
    super.initState();
    _updateActiveLine();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final size = MediaQuery.sizeOf(context);
    if (_lastViewportSize != null && _lastViewportSize != size) {
      if (_activeIndex >= 0) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToActive());
      }
    }
    _lastViewportSize = size;
  }

  @override
  void didUpdateWidget(covariant LyricsView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.lyrics != oldWidget.lyrics) {
      _lineKeys.clear();
      _activeIndex = -1;
    }
    _updateActiveLine();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _updateActiveLine() {
    final lyrics = widget.lyrics;
    if (lyrics == null || !lyrics.isTimed || lyrics.lines.isEmpty) return;

    final effectivePos = widget.position + widget.offset;
    var nextIndex = -1;
    for (var i = 0; i < lyrics.lines.length; i++) {
      final ts = lyrics.lines[i].timestamp;
      if (ts != null && ts <= effectivePos) {
        nextIndex = i;
      } else {
        break;
      }
    }

    if (nextIndex != _activeIndex) {
      _activeIndex = nextIndex;
      if (_activeIndex >= 0) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToActive());
      }
    }
  }

  void _scrollToActive({int retries = 1}) {
    if (!mounted || !_scrollController.hasClients) return;
    final key = _lineKeys[_activeIndex];
    final ctx = key?.currentContext;
    if (ctx == null) {
      if (retries > 0 && _activeIndex >= 0) {
        final approx = (_activeIndex * 48.0).clamp(
          0.0,
          _scrollController.position.maxScrollExtent,
        );
        _scrollController.jumpTo(approx);
        WidgetsBinding.instance.addPostFrameCallback(
          (_) => _scrollToActive(retries: retries - 1),
        );
      }
      return;
    }
    Scrollable.ensureVisible(
      ctx,
      alignment: 0.38,
      duration: AppMotion.duration(context, baseMs: 420),
      curve: AppMotion.decelerate,
    );
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsService>();
    if (!settings.lyricsEnabled) {
      return const SizedBox.shrink();
    }

    final lyrics = widget.lyrics;
    if (lyrics == null || lyrics.isEmpty) {
      return const SizedBox.shrink();
    }

    _ensureFont(settings.lyricsFontFamily);
    final fontFamily = _resolvedFontFamily;
    final textAlign = switch (settings.lyricsAlignment) {
      'center' => TextAlign.center,
      'end' => TextAlign.end,
      _ => TextAlign.start,
    };
    final crossAlign = switch (settings.lyricsAlignment) {
      'center' => CrossAxisAlignment.center,
      'end' => CrossAxisAlignment.end,
      _ => CrossAxisAlignment.start,
    };
    final align = switch (settings.lyricsAlignment) {
      'center' => Alignment.center,
      'end' => Alignment.centerRight,
      _ => Alignment.centerLeft,
    };

    // Harmonoid-style sizing: small dim inactive lines, ~1.8x pure white active line,
    // no shadow or outline.
    final inactiveSize = settings.lyricsFontSizeMin.clamp(14.0, 24.0);
    final activeSize = (inactiveSize * 1.8).clamp(26.0, 56.0);

    if (!lyrics.isTimed) {
      return SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
        child: Column(
          crossAxisAlignment: crossAlign,
          children: [
            for (final line in lyrics.lines)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Text(
                  line.text,
                  textAlign: textAlign,
                  style: TextStyle(
                    color: Colors.white,
                    fontFamily: fontFamily,
                    fontSize: inactiveSize,
                    height: 1.45,
                  ),
                ),
              ),
          ],
        ),
      );
    }

    final effectivePos = widget.position + widget.offset;
    final animationsEnabled = settings.enableAnimations;
    final firstTs = lyrics.lines.first.timestamp;
    final hasIntro = firstTs != null && firstTs > const Duration(milliseconds: 500);
    final inIntro = hasIntro && _activeIndex < 0;
    final itemCount = lyrics.lines.length + (hasIntro ? 1 : 0);

    return ShaderMask(
      shaderCallback: (bounds) => const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Colors.transparent,
          Colors.white,
          Colors.white,
          Colors.transparent,
        ],
        stops: [0.0, 0.08, 0.88, 1.0],
      ).createShader(bounds),
      blendMode: BlendMode.dstIn,
      child: ListView.builder(
        controller: _scrollController,
        padding: const EdgeInsets.fromLTRB(24, 48, 24, 96),
        itemCount: itemCount,
        itemBuilder: (context, rawIndex) {
          if (hasIntro && rawIndex == 0) {
            return _IntroDotsRow(
              alignment: align,
              active: inIntro,
              duration: animationsEnabled
                  ? AppMotion.duration(context, baseMs: 320)
                  : Duration.zero,
            );
          }

          final index = hasIntro ? rawIndex - 1 : rawIndex;
          final line = lyrics.lines[index];
          final isActive = index == _activeIndex;
          final distance =
              _activeIndex < 0 ? index + 1 : (index - _activeIndex).abs();
          final blurBucket = isActive ? 0 : distance.clamp(1, 4);
          final blurFilter = blurBucket > 0 ? _blurCache[blurBucket] : null;
          final opacity = isActive
              ? 1.0
              : (0.34 - (distance - 1) * 0.06).clamp(0.14, 0.34);

          final key = _lineKeys.putIfAbsent(index, () => GlobalKey());

          return _LyricLineTile(
            key: key,
            line: line,
            isActive: isActive,
            effectivePos: effectivePos,
            fontFamily: fontFamily,
            activeSize: activeSize,
            inactiveSize: inactiveSize,
            opacity: opacity,
            blurFilter: blurFilter,
            textAlign: textAlign,
            animDuration: animationsEnabled
                ? AppMotion.duration(context, baseMs: 260)
                : Duration.zero,
            onTap: line.timestamp != null
                ? () => widget.onSeek(line.timestamp!)
                : null,
          );
        },
      ),
    );
  }
}

class _IntroDotsRow extends StatelessWidget {
  const _IntroDotsRow({
    required this.alignment,
    required this.active,
    required this.duration,
  });

  final Alignment alignment;
  final bool active;
  final Duration duration;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: alignment,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: AnimatedOpacity(
          duration: duration,
          curve: Curves.easeOutCubic,
          opacity: active ? 0.85 : 0.12,
          child: AnimatedScale(
            duration: duration,
            curve: Curves.easeOutCubic,
            scale: active ? 1.0 : 0.45,
            alignment: alignment,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: List.generate(
                3,
                (i) => Container(
                  width: 8,
                  height: 8,
                  margin: EdgeInsets.only(right: i < 2 ? 8 : 0),
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _LyricLineTile extends StatelessWidget {
  const _LyricLineTile({
    super.key,
    required this.line,
    required this.isActive,
    required this.effectivePos,
    required this.fontFamily,
    required this.activeSize,
    required this.inactiveSize,
    required this.opacity,
    required this.blurFilter,
    required this.textAlign,
    required this.animDuration,
    required this.onTap,
  });

  final LyricLine line;
  final bool isActive;
  final Duration effectivePos;
  final String? fontFamily;
  final double activeSize;
  final double inactiveSize;
  final double opacity;
  final ui.ImageFilter? blurFilter;
  final TextAlign textAlign;
  final Duration animDuration;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final fontSize = isActive
        ? (line.isBackground ? activeSize * 0.72 : activeSize)
        : (line.isBackground ? inactiveSize * 0.85 : inactiveSize);

    final textWidget = _buildText(fontSize);
    final filtered = blurFilter != null
        ? RepaintBoundary(
            child: ImageFiltered(
              imageFilter: blurFilter!,
              child: textWidget,
            ),
          )
        : textWidget;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: AnimatedDefaultTextStyle(
          duration: animDuration,
          curve: AppMotion.decelerate,
          style: TextStyle(
            color: isActive
                ? Colors.white
                : Colors.white.withValues(alpha: opacity),
            fontFamily: fontFamily,
            fontSize: fontSize,
            fontWeight: isActive ? FontWeight.w800 : FontWeight.w600,
            height: 1.42,
          ),
          child: filtered,
        ),
      ),
    );
  }

  Widget _buildText(double fontSize) {
    // Use Text.rich for word-timed lines so Devanagari/complex-script shaping,
    // ligatures, and shirorekha stay continuous without seams.
    if (isActive && line.words.isNotEmpty) {
      return Text.rich(
        TextSpan(
          children: [
            for (final word in line.words)
              TextSpan(
                text: word.text,
                style: TextStyle(
                  color: word.timestamp <= effectivePos
                      ? Colors.white
                      : Colors.white.withValues(alpha: 0.45),
                ),
              ),
          ],
        ),
        textAlign: textAlign,
      );
    }

    return Text(
      line.text.isEmpty ? '♪' : line.text,
      textAlign: textAlign,
    );
  }
}
