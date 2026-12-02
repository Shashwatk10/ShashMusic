// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Shashwat Kushwaha

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:window_manager/window_manager.dart';

import 'package:shash_music/data/database.dart';
import 'package:shash_music/data/models/track.dart';
import 'package:shash_music/services/audio_service.dart';
import 'package:shash_music/services/palette_service.dart';
import 'package:shash_music/services/queue_service.dart';
import 'package:shash_music/services/settings_service.dart';
import 'package:shash_music/services/smtc_service.dart';

/// High-level playback coordinator that bridges [AudioService] (low-level
/// media_kit wrapper), [QueueService], SMTC media controls, and state restore.
class PlaybackService extends ChangeNotifier {
  PlaybackService({
    required AudioService audioService,
    required QueueService queueService,
    AppDatabase? database,
    SettingsService? settingsService,
  })  : _audio = audioService,
        _queue = queueService,
        _db = database,
        _settings = settingsService {
    _smtc = WindowsSmtcService(
      onPlay: resume,
      onPause: pause,
      onNext: next,
      onPrevious: previous,
      onSeek: seekTo,
    );
    _completionSub = _audio.completedStream.listen((completed) {
      if (completed) _onTrackCompleted();
    });
    _playingSub = _audio.playingStream.listen((playing) {
      _isPlaying = playing;
      _smtc.updatePlaybackState(playing, position: _position, duration: _duration);
      notifyListeners();
    });
    _positionSub = _audio.positionStream.listen((pos) {
      if (_disposed) return;
      _position = pos;
      positionNotifier.value = pos;
      final now = DateTime.now();
      if (_duration.inMilliseconds > 0 &&
          now.difference(_lastTaskbarUpdate).inMilliseconds >= 500) {
        _lastTaskbarUpdate = now;
        _smtc.updatePlaybackState(_isPlaying, position: pos, duration: _duration);
        if (_settings?.showTaskbarProgress == true) {
          final progress =
              (pos.inMilliseconds / _duration.inMilliseconds).clamp(0.0, 1.0);
          windowManager.setProgressBar(progress).catchError((_) {});
        }
      }
    });
    _durationSub = _audio.durationStream.listen((dur) {
      _duration = dur;
      notifyListeners();
    });
  }

  final AudioService _audio;
  final QueueService _queue;
  final AppDatabase? _db;
  final SettingsService? _settings;
  late final MediaControlsService _smtc;
  late final StreamSubscription<bool> _completionSub;
  late final StreamSubscription<bool> _playingSub;
  late final StreamSubscription<Duration> _positionSub;
  late final StreamSubscription<Duration> _durationSub;

  Duration _position = Duration.zero;
  final ValueNotifier<Duration> positionNotifier = ValueNotifier(Duration.zero);
  Duration _duration = Duration.zero;
  bool _isPlaying = false;
  double _volume = 1.0;
  Timer? _sleepTimer;
  DateTime? _sleepEnd;
  bool _disposed = false;
  DateTime _lastTaskbarUpdate = DateTime.fromMillisecondsSinceEpoch(0);

  Duration? get sleepTimerRemaining {
    if (_sleepEnd == null) return null;
    final diff = _sleepEnd!.difference(DateTime.now());
    return diff.isNegative ? null : diff;
  }

  void setSleepTimer(Duration? duration) {
    _sleepTimer?.cancel();
    if (duration == null) {
      _sleepEnd = null;
      notifyListeners();
      return;
    }
    _sleepEnd = DateTime.now().add(duration);
    _sleepTimer = Timer(duration, () {
      _sleepEnd = null;
      pause();
    });
    notifyListeners();
  }

  // ── Streams & getters ─────────────────────────────────────────────────
  Stream<Duration> get positionStream => _audio.positionStream;
  Stream<Duration> get durationStream => _audio.durationStream;
  Stream<AudioPlaybackState> get stateStream => _audio.stateStream;

  Duration get position => _position;
  Duration get duration => _duration;
  bool get isPlaying => _isPlaying;
  Track? get currentTrack => _queue.currentTrack;
  bool get hasTrack => currentTrack != null;
  bool get isShuffle => _queue.shuffleMode == ShuffleMode.on;
  RepeatMode get repeatMode => _queue.repeatMode;
  double get volume => _volume;

  // ── Playback commands ─────────────────────────────────────────────────
  Timer? _postSkipDebounce;

  Future<void> _startTrack(Track track) async {
    saveState();
    _postSkipDebounce?.cancel();
    _postSkipDebounce = Timer(const Duration(milliseconds: 150), () {
      if (_queue.currentTrack?.filePath != track.filePath) return;
      _smtc.updateTrack(track);
      if (track.id > 0) {
        _db?.addToHistory(track.id);
      }
      _prewarmPalettes();
    });
    await _audio.play(track.filePath);
  }

  void _prewarmPalettes() {
    final cur = _queue.currentTrack;
    if (cur != null) {
      PaletteService.extractPalette(cur.coverPath);
    }
    final q = _queue.queue;
    final nextIdx = _queue.currentIndex + 1;
    if (nextIdx >= 0 && nextIdx < q.length) {
      PaletteService.extractPalette(q[nextIdx].coverPath);
    }
  }

  Future<void> play(Track track) async {
    _queue.setQueue([track], startIndex: 0);
    await _startTrack(track);
    notifyListeners();
  }

  Future<void> playAll(List<Track> tracks, {int startIndex = 0}) async {
    if (tracks.isEmpty) return;
    _queue.setQueue(tracks, startIndex: startIndex);
    final track = _queue.currentTrack;
    if (track != null) {
      await _startTrack(track);
    }
    notifyListeners();
  }

  Future<void> playShuffled(List<Track> tracks) async {
    if (tracks.isEmpty) return;
    _queue.setShuffledQueue(tracks);
    _settings?.savedShuffle = true;
    final track = _queue.currentTrack;
    if (track != null) {
      await _startTrack(track);
    }
    notifyListeners();
  }

  Future<void> playAt(int index) async {
    if (index < 0 || index >= _queue.queue.length) return;
    _queue.setQueue(_queue.queue, startIndex: index);
    final track = _queue.currentTrack;
    if (track != null) {
      await _startTrack(track);
    }
    notifyListeners();
  }

  Future<void> playNext() async {
    if (_queue.next()) {
      final track = _queue.currentTrack;
      notifyListeners();
      if (track != null) await _startTrack(track);
    } else {
      await _audio.stop();
      notifyListeners();
    }
  }

  Future<void> next() => playNext();

  Future<void> playPrevious() async {
    if (_position.inSeconds > 3) {
      await seekTo(Duration.zero);
      return;
    }
    if (_queue.previous()) {
      final track = _queue.currentTrack;
      notifyListeners();
      if (track != null) await _startTrack(track);
    }
  }

  void saveState() {
    final s = _settings;
    if (s == null) return;
    s.savedVolume = _volume;
    s.savedQueuePaths = _queue.queue.map((t) => t.filePath).toList();
    s.savedQueueIndex = _queue.currentIndex;
    s.savedPositionMs = _position.inMilliseconds;
  }

  Future<void> restoreState() async {
    final s = _settings;
    final db = _db;
    if (s == null || db == null) return;
    _volume = s.savedVolume.clamp(0.0, 1.0);
    await _audio.setVolume(_volume);
    await _audio.setVolumeBoost(s.volumeBoost);
    await _audio.setSpeed(s.audioSpeed);
    await _audio.setPitch(s.audioPitch);
    _audio.setCrossfade(
      enabled: s.crossfadeEnabled,
      seconds: s.crossfadeSeconds,
    );
    await _audio.setReplayGain(s.replayGainMode, s.preAmpGain);

    _queue.repeatMode = switch (s.savedRepeatMode) {
      'all' => RepeatMode.all,
      'one' => RepeatMode.one,
      _ => RepeatMode.none,
    };
    _queue.shuffleMode = s.savedShuffle ? ShuffleMode.on : ShuffleMode.off;

    final paths = s.savedQueuePaths;
    if (paths.isEmpty) {
      notifyListeners();
      return;
    }
    final restored = <Track>[];
    for (final p in paths) {
      final t = db.getTrackByPath(p);
      if (t != null) restored.add(t);
    }
    if (restored.isNotEmpty) {
      final idx = s.savedQueueIndex.clamp(0, restored.length - 1);
      _queue.setQueue(restored, startIndex: idx);
      final current = _queue.currentTrack;
      _smtc.updateTrack(current);
      if (current != null) {
        final pos = Duration(milliseconds: s.savedPositionMs.clamp(0, current.duration.inMilliseconds));
        _position = pos;
        positionNotifier.value = pos;
        _duration = current.duration;
        _prewarmPalettes();
        await _audio.preparePaused(current.filePath, pos);
      }
      notifyListeners();
    }
  }

  Future<void> previous() => playPrevious();

  Future<void> pause() async {
    await _audio.pause();
    saveState();
    notifyListeners();
  }

  Future<void> resume() async {
    await _audio.resume();
    notifyListeners();
  }

  /// Releases the underlying audio player's file handle (e.g. before safe tag
  /// writing on Windows) without clearing the queue.
  Future<void> releaseFileHandle() async {
    await _audio.stop();
  }

  /// Reopens the current track (after tag editing) at [position].
  Future<void> reopenCurrentAt(Duration position, {required bool play}) async {
    final track = _queue.currentTrack;
    if (track == null) return;
    if (play) {
      await _audio.play(track.filePath);
      if (position > Duration.zero) {
        await _audio.seek(position);
      }
    } else {
      await _audio.preparePaused(track.filePath, position);
    }
    _smtc.updateTrack(track);
    notifyListeners();
  }

  Future<void> togglePlayPause() async {
    if (_isPlaying) {
      await pause();
    } else {
      await resume();
    }
  }

  Future<void> seek(Duration position) async {
    await _audio.seek(position);
  }

  Future<void> seekTo(Duration position) => seek(position);

  Future<void> setVolume(double value) async {
    _volume = value.clamp(0.0, 1.0);
    _settings?.savedVolume = _volume;
    await _audio.setVolume(_volume);
    notifyListeners();
  }

  void toggleShuffle() {
    _queue.shuffleMode =
        isShuffle ? ShuffleMode.off : ShuffleMode.on;
    _settings?.savedShuffle = isShuffle;
    notifyListeners();
  }

  void cycleRepeatMode() {
    _queue.repeatMode = switch (_queue.repeatMode) {
      RepeatMode.none => RepeatMode.all,
      RepeatMode.all => RepeatMode.one,
      RepeatMode.one => RepeatMode.none,
    };
    _settings?.savedRepeatMode = _queue.repeatMode.name;
    notifyListeners();
  }

  // ── Internal ──────────────────────────────────────────────────────────
  void _onTrackCompleted() {
    if (_queue.repeatMode == RepeatMode.one) {
      final track = _queue.currentTrack;
      if (track != null) _audio.play(track.filePath);
      return;
    }
    playNext();
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _postSkipDebounce?.cancel();
    _sleepTimer?.cancel();
    _completionSub.cancel();
    _playingSub.cancel();
    _positionSub.cancel();
    _durationSub.cancel();
    positionNotifier.dispose();
    _smtc.dispose();
    _audio.dispose();
    super.dispose();
  }
}
