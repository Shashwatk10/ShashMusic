// SPDX-License-Identifier: GPL-3.0-only
// Copyright 2026 Shashwat Kushwaha

import 'dart:async';

import 'package:flutter/foundation.dart';

import 'package:shash_music/data/models/track.dart';
import 'package:shash_music/services/audio_service.dart';
import 'package:shash_music/services/queue_service.dart';

/// High‑level playback coordinator that bridges [AudioService] (low‑level
/// media_kit wrapper) with [QueueService] (queue / shuffle / repeat state).
class PlaybackService extends ChangeNotifier {
  PlaybackService({
    required AudioService audioService,
    required QueueService queueService,
  })  : _audio = audioService,
        _queue = queueService {
    // Auto‑advance when the current track finishes.
    _completionSub = _audio.player.stream.completed.listen((completed) {
      if (completed) _onTrackCompleted();
    });
  }

  final AudioService _audio;
  final QueueService _queue;
  late final StreamSubscription<bool> _completionSub;

  // ── Streams & getters ─────────────────────────────────────────────────
  Stream<Duration> get position => _audio.positionStream;
  Stream<Duration> get duration => _audio.durationStream;
  Stream<AudioPlaybackState> get stateStream => _audio.stateStream;
  bool get isPlaying => _audio.player.state.playing;
  Track? get currentTrack => _queue.currentTrack;

  // ── Playback commands ─────────────────────────────────────────────────
  Future<void> play(Track track) async {
    _queue.setQueue([track], startIndex: 0);
    await _audio.play(track.filePath);
    notifyListeners();
  }

  Future<void> playAll(List<Track> tracks, {int startIndex = 0}) async {
    _queue.setQueue(tracks, startIndex: startIndex);
    final track = _queue.currentTrack;
    if (track != null) {
      await _audio.play(track.filePath);
    }
    notifyListeners();
  }

  Future<void> playNext() async {
    if (_queue.next()) {
      final track = _queue.currentTrack;
      if (track != null) await _audio.play(track.filePath);
      notifyListeners();
    } else {
      await _audio.stop();
      notifyListeners();
    }
  }

  Future<void> playPrevious() async {
    if (_queue.previous()) {
      final track = _queue.currentTrack;
      if (track != null) await _audio.play(track.filePath);
      notifyListeners();
    }
  }

  Future<void> pause() async {
    await _audio.pause();
    notifyListeners();
  }

  Future<void> resume() async {
    await _audio.resume();
    notifyListeners();
  }

  Future<void> togglePlayPause() async {
    if (isPlaying) {
      await pause();
    } else {
      await resume();
    }
  }

  Future<void> seek(Duration position) async {
    await _audio.seek(position);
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
    _completionSub.cancel();
    _audio.dispose();
    super.dispose();
  }
}
