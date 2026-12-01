// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Shashwat Kushwaha

import 'dart:async';

import 'package:media_kit/media_kit.dart';
import 'package:shash_music/services/app_logger.dart';

/// Low-level audio playback wrapper around libmpv via `media_kit`.
///
/// Supports speed, pitch, volume boost, ReplayGain, exclusive audio,
/// 10-band equalizer, and dual-player crossfade.
class AudioService {
  AudioService({bool testMode = false})
      : _players = testMode
            ? const []
            : [
                Player(configuration: const PlayerConfiguration(pitch: true)),
                Player(configuration: const PlayerConfiguration(pitch: true)),
              ];

  final List<Player> _players;
  int _activeIndex = 0;

  bool get isTestMode => _players.isEmpty;
  Player get player => _players[_activeIndex];
  Player get _secondaryPlayer => _players[1 - _activeIndex];

  double _volume = 1.0;
  double _volumeBoost = 100.0; // 100..200
  double _speed = 1.0;
  double _pitch = 1.0;
  final List<double> _eqGains = List<double>.filled(10, 0.0);
  bool _crossfadeEnabled = false;
  int _crossfadeSeconds = 4;
  Timer? _fadeTimer;
  bool _disposed = false;
  int _playGeneration = 0;
  Future<void> _commandQueue = Future<void>.value();

  Future<void> _enqueue(Future<void> Function() fn) {
    final next = _commandQueue.then((_) async {
      if (_disposed) return;
      await fn();
    });
    _commandQueue = next.catchError((Object _) {});
    return next;
  }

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
  Future<void> play(String filePath) {
    _fadeTimer?.cancel();
    _fadeTimer = null;
    final gen = ++_playGeneration;
    if (isTestMode || _disposed) return Future<void>.value();

    return _enqueue(() async {
      if (_disposed || gen != _playGeneration) return;
      if (_crossfadeEnabled && player.state.playing) {
        await _crossfadeTo(filePath, gen);
        return;
      }
      await _secondaryPlayer.stop();
      if (_disposed || gen != _playGeneration) return;
      await player.open(Media(filePath));
      if (_disposed || gen != _playGeneration) return;
      await _applyPlaybackParams(player, _effectiveVolume());
    });
  }

  /// Opens [filePath] in a paused state and seeks to [position] (used on startup restore).
  Future<void> preparePaused(String filePath, Duration position) {
    if (isTestMode || _disposed) return Future<void>.value();
    final gen = ++_playGeneration;
    return _enqueue(() async {
      if (_disposed || gen != _playGeneration) return;
      await player.open(Media(filePath), play: false);
      if (_disposed || gen != _playGeneration) return;
      await _applyPlaybackParams(player, _effectiveVolume());
      if (position > Duration.zero && gen == _playGeneration) {
        await player.seek(position);
      }
    });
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
    await _rebuildAudioFiltersFor(p);
  }

  double _effectiveVolume() => (_volume * _volumeBoost).clamp(0.0, 200.0);

  Future<void> pause() {
    _fadeTimer?.cancel();
    if (isTestMode || _disposed) return Future<void>.value();
    return _enqueue(() async {
      await player.pause();
      await _secondaryPlayer.stop();
    });
  }

  Future<void> resume() {
    if (isTestMode || _disposed) return Future<void>.value();
    return _enqueue(() => player.play());
  }

  Future<void> stop() {
    _fadeTimer?.cancel();
    ++_playGeneration;
    if (isTestMode || _disposed) return Future<void>.value();
    return _enqueue(() async {
      await player.stop();
      await _secondaryPlayer.stop();
    });
  }

  Future<void> seek(Duration position) {
    if (isTestMode || _disposed) return Future<void>.value();
    return _enqueue(() => player.seek(position));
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
    await _rebuildAudioFilters();
  }

  Future<void> setPitch(double pitch) async {
    _pitch = pitch.clamp(0.5, 2.0);
    if (isTestMode || _disposed) return;
    await _rebuildAudioFilters();
  }

  Future<void> setEqualizer(List<double> gainsDb) async {
    for (var i = 0; i < _eqGains.length && i < gainsDb.length; i++) {
      _eqGains[i] = gainsDb[i].clamp(-12.0, 12.0);
    }
    if (isTestMode || _disposed) return;
    await _rebuildAudioFilters();
  }

  Future<void> _rebuildAudioFilters() async {
    for (final p in _players) {
      await _rebuildAudioFiltersFor(p);
    }
  }

  Future<void> _rebuildAudioFiltersFor(Player p) async {
    final platform = p.platform;
    if (platform is! NativePlayer) return;

    final eqFilters = <String>[];
    const freqs = [31, 62, 125, 250, 500, 1000, 2000, 4000, 8000, 16000];
    for (var i = 0; i < freqs.length; i++) {
      final g = _eqGains[i];
      if (g.abs() > 0.05) {
        eqFilters.add(
            'equalizer=f=${freqs[i]}:width_type=o:w=1:g=${g.toStringAsFixed(1)}');
      }
    }

    final pitchDefault = (_pitch - 1.0).abs() <= 0.005;
    final speedDefault = (_speed - 1.0).abs() <= 0.005;

    final afParts = <String>[];
    String mpvSpeed;
    String pitchCorrection;

    if (pitchDefault && speedDefault) {
      pitchCorrection = 'yes';
      mpvSpeed = '1.0';
    } else {
      // media_kit's native pitch mechanism: disable pitch correction so mpv
      // `speed` shifts pitch, and compensate tempo via `scaletempo:scale`.
      pitchCorrection = 'no';
      mpvSpeed = _pitch.toStringAsFixed(6);
      final scale = (_speed / _pitch).clamp(0.25, 4.0);
      afParts.add('scaletempo:scale=${scale.toStringAsFixed(8)}');
    }

    if (eqFilters.isNotEmpty) {
      afParts.add('lavfi=[${eqFilters.join(',')}]');
    }

    final af = afParts.join(',');
    await platform.setProperty('audio-pitch-correction', pitchCorrection);
    await platform.setProperty('speed', mpvSpeed);
    await platform.setProperty('af', af);
    AppLogger.log(
      'audio: speed=$_speed pitch=$_pitch -> mpv speed=$mpvSpeed '
      'pitchCorrection=$pitchCorrection af="$af"',
    );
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
