// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Shashwat Kushwaha

import 'dart:async';

import 'package:media_kit/media_kit.dart';

/// Low-level audio playback wrapper around libmpv via `media_kit`.
///
/// Supports speed, pitch, volume boost, ReplayGain, exclusive audio,
/// 10-band equalizer, and dual-player crossfade.
class AudioService {
  AudioService({bool testMode = false})
      : _players = testMode ? const [] : [Player(), Player()];

  final List<Player> _players;
  int _activeIndex = 0;

  bool get isTestMode => _players.isEmpty;
  Player get player => _players[_activeIndex];
  Player get _secondaryPlayer => _players[1 - _activeIndex];

  double _volume = 1.0;
  double _volumeBoost = 100.0; // 100..200
  double _speed = 1.0;
  double _pitch = 1.0;
  bool _crossfadeEnabled = false;
  int _crossfadeSeconds = 4;
  Timer? _fadeTimer;
  bool _disposed = false;
  int _playGeneration = 0;

  // ── Streams ───────────────────────────────────────────────────────────
  Stream<Duration> get positionStream =>
      isTestMode ? const Stream.empty() : player.stream.position;
  Stream<Duration> get durationStream =>
      isTestMode ? const Stream.empty() : player.stream.duration;
  Stream<bool> get playingStream =>
      isTestMode ? const Stream.empty() : player.stream.playing;
  Stream<bool> get completedStream =>
      isTestMode ? const Stream.empty() : player.stream.completed;

  Stream<AudioPlaybackState> get stateStream => isTestMode
      ? const Stream.empty()
      : player.stream.playing.map((playing) =>
          playing ? AudioPlaybackState.playing : AudioPlaybackState.paused);

  double get speed => _speed;
  double get pitch => _pitch;
  double get volumeBoost => _volumeBoost;
  bool get crossfadeEnabled => _crossfadeEnabled;
  int get crossfadeSeconds => _crossfadeSeconds;

  // ── Controls ──────────────────────────────────────────────────────────
  Future<void> play(String filePath) async {
    _fadeTimer?.cancel();
    _fadeTimer = null;
    final gen = ++_playGeneration;
    if (isTestMode || _disposed) return;

    if (_crossfadeEnabled && player.state.playing) {
      await _crossfadeTo(filePath, gen);
      return;
    }
    await _secondaryPlayer.stop();
    if (_disposed || gen != _playGeneration) return;
    await player.open(Media(filePath));
    if (_disposed || gen != _playGeneration) return;
    await _applyPlaybackParams(player, _effectiveVolume());
  }

  /// Opens [filePath] in a paused state and seeks to [position] (used on startup restore).
  Future<void> preparePaused(String filePath, Duration position) async {
    if (isTestMode || _disposed) return;
    await player.open(Media(filePath), play: false);
    if (_disposed) return;
    await _applyPlaybackParams(player, _effectiveVolume());
    if (position > Duration.zero) {
      await player.seek(position);
    }
  }

  Future<void> _crossfadeTo(String filePath, int gen) async {
    final outgoing = player;
    final incoming = _secondaryPlayer;
    _activeIndex = 1 - _activeIndex;

    await incoming.setVolume(0);
    if (_disposed || gen != _playGeneration) return;
    await incoming.open(Media(filePath));
    if (_disposed || gen != _playGeneration) {
      await outgoing.stop();
      return;
    }
    await _applyPlaybackParams(incoming, 0);

    final totalMs = (_crossfadeSeconds * 1000).clamp(500, 30000);
    const steps = 20;
    final stepMs = (totalMs / steps).round();
    final targetVol = _effectiveVolume();
    var step = 0;

    _fadeTimer = Timer.periodic(Duration(milliseconds: stepMs), (timer) {
      if (_disposed || gen != _playGeneration) {
        timer.cancel();
        return;
      }
      step++;
      final t = (step / steps).clamp(0.0, 1.0);
      incoming.setVolume(targetVol * t);
      outgoing.setVolume(targetVol * (1.0 - t));
      if (step >= steps) {
        timer.cancel();
        outgoing.stop();
      }
    });
  }

  Future<void> _applyPlaybackParams(Player p, double vol) async {
    await p.setVolume(vol);
    await p.setRate(_speed);
    await p.setPitch(_pitch);
  }

  double _effectiveVolume() => (_volume * _volumeBoost).clamp(0.0, 200.0);

  Future<void> pause() async {
    _fadeTimer?.cancel();
    if (isTestMode) return;
    await player.pause();
    await _secondaryPlayer.stop();
  }

  Future<void> resume() async {
    if (isTestMode) return;
    await player.play();
  }

  Future<void> stop() async {
    _fadeTimer?.cancel();
    if (isTestMode) return;
    await player.stop();
    await _secondaryPlayer.stop();
  }

  Future<void> seek(Duration position) async {
    if (isTestMode) return;
    await player.seek(position);
  }

  Future<void> setVolume(double volume) async {
    _volume = volume.clamp(0.0, 1.0);
    if (isTestMode) return;
    await player.setVolume(_effectiveVolume());
  }

  Future<void> setVolumeBoost(double boostPercent) async {
    _volumeBoost = boostPercent.clamp(100.0, 200.0);
    if (isTestMode || _disposed) return;
    await player.setVolume(_effectiveVolume());
  }

  Future<void> setSpeed(double speed) async {
    _speed = speed.clamp(0.25, 3.0);
    if (isTestMode || _disposed) return;
    await player.setRate(_speed);
  }

  Future<void> setPitch(double pitch) async {
    _pitch = pitch.clamp(0.5, 2.0);
    if (isTestMode || _disposed) return;
    await player.setPitch(_pitch);
  }

  void setCrossfade({required bool enabled, required int seconds}) {
    _crossfadeEnabled = enabled;
    _crossfadeSeconds = seconds.clamp(2, 30);
  }

  Future<void> setReplayGain(String mode, double preAmpDb) async {
    for (final p in _players) {
      final platform = p.platform;
      if (platform is NativePlayer) {
        await platform.setProperty('replaygain', mode == 'off' ? 'no' : mode);
        await platform.setProperty(
            'replaygain-preamp', preAmpDb.toStringAsFixed(2));
      }
    }
  }

  Future<bool> setExclusiveAudio(bool enabled) async {
    try {
      for (final p in _players) {
        final platform = p.platform;
        if (platform is NativePlayer) {
          await platform.setProperty('audio-exclusive', enabled ? 'yes' : 'no');
        }
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> setEqualizer(List<double> gainsDb) async {
    // 10 ISO bands: 31, 62, 125, 250, 500, 1k, 2k, 4k, 8k, 16k Hz
    const freqs = [31, 62, 125, 250, 500, 1000, 2000, 4000, 8000, 16000];
    final filters = <String>[];
    for (var i = 0; i < freqs.length && i < gainsDb.length; i++) {
      final g = gainsDb[i].clamp(-12.0, 12.0);
      if (g.abs() > 0.05) {
        filters.add(
            'equalizer=f=${freqs[i]}:width_type=o:w=1:g=${g.toStringAsFixed(1)}');
      }
    }
    final af = filters.isEmpty ? '' : 'lavfi=[${filters.join(',')}]';
    for (final p in _players) {
      final platform = p.platform;
      if (platform is NativePlayer) {
        await platform.setProperty('af', af);
      }
    }
  }

  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    _playGeneration++;
    _fadeTimer?.cancel();
    _fadeTimer = null;
    for (final p in _players) {
      await p.dispose();
    }
  }
}

enum AudioPlaybackState { playing, paused, stopped }
