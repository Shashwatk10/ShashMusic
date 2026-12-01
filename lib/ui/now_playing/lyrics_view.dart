// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Shashwat Kushwaha

import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:shash_music/core/motion.dart';
import 'package:shash_music/data/models/lyric_line.dart';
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

  void _scrollToActive() {
    if (!mounted || !_scrollController.hasClients) return;
    final key = _lineKeys[_activeIndex];
    final ctx = key?.currentContext;
    if (ctx == null) return;
    Scrollable.ensureVisible(
      ctx,
      alignment: 0.38,
      duration: AppMotion.duration(context, baseMs: 420),
      curve: AppMotion.decelerate,
    );
  }

  @override
  Widget build(BuildContext context) {
    final lyrics = widget.lyrics;
    if (lyrics == null || lyrics.isEmpty) {
      return const SizedBox.shrink();
    }

    if (!lyrics.isTimed) {
      return SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final line in lyrics.lines)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Text(
                  line.text,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    height: 1.45,
                  ),
                ),
              ),
          ],
        ),
      );
    }

    final effectivePos = widget.position + widget.offset;
    final animationsEnabled = context.watch<SettingsService>().enableAnimations;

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
        itemCount: lyrics.lines.length,
        itemBuilder: (context, index) {
          final line = lyrics.lines[index];
          final isActive = index == _activeIndex;
          final distance = _activeIndex < 0 ? 1 : (index - _activeIndex).abs();
          final blurSigma = isActive ? 0.0 : (distance * 0.9).clamp(0.5, 3.2);
          final opacity = isActive
              ? 1.0
              : (0.48 - (distance - 1) * 0.08).clamp(0.18, 0.48);

          final key = _lineKeys.putIfAbsent(index, () => GlobalKey());

          return Padding(
            key: key,
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: InkWell(
              onTap: line.timestamp != null
                  ? () => widget.onSeek(line.timestamp!)
                  : null,
              borderRadius: BorderRadius.circular(8),
              child: AnimatedDefaultTextStyle(
                duration: animationsEnabled
                    ? AppMotion.duration(context, baseMs: 260)
                    : Duration.zero,
                curve: AppMotion.decelerate,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: opacity),
                  fontSize: isActive
                      ? (line.isBackground ? 32 : 44)
                      : (line.isBackground ? 20 : 24),
                  fontWeight: isActive ? FontWeight.w600 : FontWeight.w400,
                  height: 1.25,
                ),
                child: blurSigma <= 0.1
                    ? _buildLineContent(line, isActive, effectivePos)
                    : ImageFiltered(
                        imageFilter: ui.ImageFilter.blur(
                          sigmaX: blurSigma,
                          sigmaY: blurSigma,
                        ),
                        child: _buildLineContent(line, isActive, effectivePos),
                      ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildLineContent(
    LyricLine line,
    bool isActive,
    Duration effectivePos,
  ) {
    if (!isActive || line.words.isEmpty) {
      return Text(line.text.isEmpty ? '♪' : line.text);
    }

    return Wrap(
      children: [
        for (final word in line.words)
          Text(
            word.text,
            style: TextStyle(
              color: word.timestamp <= effectivePos
                  ? Colors.white
                  : Colors.white.withValues(alpha: 0.45),
            ),
          ),
      ],
    );
  }
}
