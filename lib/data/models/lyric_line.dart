// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Shashwat Kushwaha

import 'package:equatable/equatable.dart';

/// A single word or syllable inside a timed lyric line (for enhanced LRC).
class LyricWord extends Equatable {
  const LyricWord({required this.timestamp, required this.text});

  final Duration timestamp;
  final String text;

  @override
  List<Object?> get props => [timestamp, text];
}

/// A single line of lyrics (either timed or plain).
class LyricLine extends Equatable {
  const LyricLine({
    this.timestamp,
    required this.text,
    this.words = const [],
    this.isBackground = false,
  });

  final Duration? timestamp;
  final String text;
  final List<LyricWord> words;
  final bool isBackground;

  bool get isTimed => timestamp != null;

  @override
  List<Object?> get props => [timestamp, text, words, isBackground];
}

/// Resolved lyrics for a track.
class TrackLyrics extends Equatable {
  const TrackLyrics({
    required this.lines,
    required this.isTimed,
    this.isInstrumental = false,
  });

  final List<LyricLine> lines;
  final bool isTimed;
  final bool isInstrumental;

  bool get isEmpty => lines.isEmpty && !isInstrumental;

  @override
  List<Object?> get props => [lines, isTimed, isInstrumental];
}
