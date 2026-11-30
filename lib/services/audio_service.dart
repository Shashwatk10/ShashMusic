// SPDX-License-Identifier: GPL-3.0-only
// Copyright 2026 Shashwat Kushwaha

import 'dart:async';

import 'package:media_kit/media_kit.dart';

/// Low‑level audio playback wrapper around a [Player] from media_kit.
class AudioService {
  AudioService() : player = Player();

  final Player player;

  // ── Streams ───────────────────────────────────────────────────────────
  Stream<Duration> get positionStream => player.stream.position;
  Stream<Duration> get durationStream => player.stream.duration;

  /// Maps [PlaylistMode] / [player.state.playing] into a simple tri‑state.
  Stream<AudioPlaybackState> get stateStream =>
      player.stream.playing.map((playing) {
        if (playing) return AudioPlaybackState.playing;
        return AudioPlaybackState.paused;
      });

  // ── Controls ──────────────────────────────────────────────────────────
  Future<void> play(String filePath) async {
    await player.open(Media(filePath));
  }

  Future<void> pause() async => player.pause();

  Future<void> resume() async => player.play();

  Future<void> stop() async => player.stop();

  Future<void> seek(Duration position) async =>
      player.seek(position);

  Future<void> setVolume(double volume) async =>
      player.setVolume(volume * 100); // media_kit uses 0‑100

  // ── Audio format info ─────────────────────────────────────────────────
  /// Returns basic audio format info from the current track, if available.
  AudioFormatInfo? get formatInfo {
    final track = player.state.track.audio;
    if (track == null) return null;
    return AudioFormatInfo(
      codec: track.codec ?? '',
      channels: track.channels ?? '',
    );
  }

  // ── Lifecycle ─────────────────────────────────────────────────────────
  Future<void> dispose() async {
    await player.dispose();
  }
}

/// Simplified playback state.
enum AudioPlaybackState { playing, paused, stopped }

/// Basic audio format metadata.
class AudioFormatInfo {
  const AudioFormatInfo({required this.codec, required this.channels});

  final String codec;
  final String channels;
}
