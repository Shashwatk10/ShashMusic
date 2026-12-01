// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Shashwat Kushwaha

import 'dart:io';

import 'package:flutter/services.dart';

import 'package:shash_music/data/models/track.dart';
import 'package:shash_music/services/app_logger.dart';

/// Platform-neutral media controls interface (SMTC on Windows).
abstract class MediaControlsService {
  void updateTrack(Track? track);
  void updatePlaybackState(bool isPlaying, {Duration? position, Duration? duration});
  void dispose();
}

/// Native Windows System Media Transport Controls (SMTC) via C++/WinRT MethodChannel.
class WindowsSmtcService implements MediaControlsService {
  static const MethodChannel _channel = MethodChannel('shash_music/smtc');

  WindowsSmtcService({
    required void Function() onPlay,
    required void Function() onPause,
    required void Function() onNext,
    required void Function() onPrevious,
    void Function(Duration position)? onSeek,
  }) {
    if (!Platform.isWindows) return;
    try {
      _channel.setMethodCallHandler((call) async {
        switch (call.method) {
          case 'onPlay':
            onPlay();
          case 'onPause':
            onPause();
          case 'onNext':
            onNext();
          case 'onPrevious':
            onPrevious();
          case 'onSeek':
            final ms = call.arguments as int?;
            if (ms != null && onSeek != null) {
              onSeek(Duration(milliseconds: ms));
            }
        }
      });
      _bound = true;
    } catch (_) {
      // No Flutter binding in pure unit tests.
    }
  }

  bool _bound = false;

  @override
  void updateTrack(Track? track) {
    if (!Platform.isWindows || !_bound) return;
    if (track == null) {
      _channel.invokeMethod<void>('clearTrack').catchError((e) {
        AppLogger.log('SMTC clearTrack failed', e);
      });
      return;
    }
    _channel.invokeMethod<void>('updateTrack', {
      'title': track.title,
      'artist': track.artist,
      'album': track.album ?? '',
      'thumbnailPath': track.coverPath ?? '',
      'durationMs': track.duration.inMilliseconds,
    }).catchError((e) {
      AppLogger.log('SMTC updateTrack failed', e);
    });
  }

  @override
  void updatePlaybackState(
    bool isPlaying, {
    Duration? position,
    Duration? duration,
  }) {
    if (!Platform.isWindows || !_bound) return;
    _channel.invokeMethod<void>('updateState', {
      'isPlaying': isPlaying,
      'positionMs': position?.inMilliseconds ?? 0,
      'durationMs': duration?.inMilliseconds ?? 0,
    }).catchError((e) {
      AppLogger.log('SMTC updateState failed', e);
    });
  }

  @override
  void dispose() {
    if (!Platform.isWindows || !_bound) return;
    _channel.setMethodCallHandler(null);
  }
}
