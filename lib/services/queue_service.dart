// SPDX-License-Identifier: GPL-3.0-only
// Copyright 2026 Shashwat Kushwaha

import 'dart:math';

import 'package:flutter/foundation.dart';

import 'package:shash_music/data/models/track.dart';

/// Manages the playback queue, shuffle and repeat state.
class QueueService extends ChangeNotifier {
  List<Track> _queue = [];
  int _currentIndex = -1;
  ShuffleMode _shuffleMode = ShuffleMode.off;
  RepeatMode _repeatMode = RepeatMode.none;

  // ── Public getters ────────────────────────────────────────────────────
  List<Track> get queue => List.unmodifiable(_queue);
  int get currentIndex => _currentIndex;
  Track? get currentTrack =>
      (_currentIndex >= 0 && _currentIndex < _queue.length)
          ? _queue[_currentIndex]
          : null;
  bool get hasNext => _currentIndex < _queue.length - 1;
  bool get hasPrevious => _currentIndex > 0;

  ShuffleMode get shuffleMode => _shuffleMode;
  RepeatMode get repeatMode => _repeatMode;

  // ── Queue manipulation ────────────────────────────────────────────────
  void setQueue(List<Track> tracks, {int startIndex = 0}) {
    _queue = List<Track>.from(tracks);
    _currentIndex = startIndex.clamp(0, _queue.length - 1);
    notifyListeners();
  }

  void addNext(Track track) {
    _queue.insert(_currentIndex + 1, track);
    notifyListeners();
  }

  void addToQueue(Track track) {
    _queue.add(track);
    notifyListeners();
  }

  void removeAt(int index) {
    if (index < 0 || index >= _queue.length) return;
    _queue.removeAt(index);
    if (index < _currentIndex) {
      _currentIndex--;
    } else if (index == _currentIndex) {
      _currentIndex = _currentIndex.clamp(0, _queue.length - 1);
    }
    notifyListeners();
  }

  void reorder(int oldIndex, int newIndex) {
    if (oldIndex == newIndex) return;
    final track = _queue.removeAt(oldIndex);
    final adjustedNew = oldIndex < newIndex ? newIndex - 1 : newIndex;
    _queue.insert(adjustedNew, track);

    // Adjust current index to follow the currently‑playing track.
    if (_currentIndex == oldIndex) {
      _currentIndex = adjustedNew;
    } else if (oldIndex < _currentIndex && adjustedNew >= _currentIndex) {
      _currentIndex--;
    } else if (oldIndex > _currentIndex && adjustedNew <= _currentIndex) {
      _currentIndex++;
    }
    notifyListeners();
  }

  void clear() {
    _queue.clear();
    _currentIndex = -1;
    notifyListeners();
  }

  // ── Navigation ────────────────────────────────────────────────────────
  /// Advances to the next track. Returns `true` if there is a next track.
  bool next() {
    if (_repeatMode == RepeatMode.one) {
      notifyListeners();
      return true;
    }
    if (hasNext) {
      _currentIndex++;
      notifyListeners();
      return true;
    }
    if (_repeatMode == RepeatMode.all && _queue.isNotEmpty) {
      if (_shuffleMode == ShuffleMode.on && _queue.length > 1) {
        final last = currentTrack;
        _queue.shuffle(Random());
        if (last != null && _queue.first == last) {
          final swapIdx = 1 + Random().nextInt(_queue.length - 1);
          final tmp = _queue[0];
          _queue[0] = _queue[swapIdx];
          _queue[swapIdx] = tmp;
        }
      }
      _currentIndex = 0;
      notifyListeners();
      return true;
    }
    return false;
  }

  /// Goes to the previous track. Returns `true` if there is a previous track.
  bool previous() {
    if (hasPrevious) {
      _currentIndex--;
      notifyListeners();
      return true;
    }
    if (_repeatMode == RepeatMode.all && _queue.isNotEmpty) {
      _currentIndex = _queue.length - 1;
      notifyListeners();
      return true;
    }
    return false;
  }

  // ── Shuffle / Repeat ──────────────────────────────────────────────────
  set shuffleMode(ShuffleMode mode) {
    _shuffleMode = mode;
    if (mode == ShuffleMode.on) {
      shuffle();
    }
    notifyListeners();
  }

  set repeatMode(RepeatMode mode) {
    _repeatMode = mode;
    notifyListeners();
  }

  /// Randomises the queue while keeping the current track at index 0.
  void shuffle() {
    if (_queue.length <= 1) return;
    final current = currentTrack;
    _queue.shuffle(Random());
    if (current != null) {
      _queue.remove(current);
      _queue.insert(0, current);
      _currentIndex = 0;
    }
    notifyListeners();
  }

  /// Sets [tracks] as the queue, picks a random starting track, and shuffles
  /// the remaining tracks so every track plays once before repeating.
  void setShuffledQueue(List<Track> tracks) {
    if (tracks.isEmpty) return;
    _queue = List<Track>.from(tracks)..shuffle(Random());
    _currentIndex = 0;
    _shuffleMode = ShuffleMode.on;
    notifyListeners();
  }
}

enum ShuffleMode { off, on }

enum RepeatMode { none, all, one }
