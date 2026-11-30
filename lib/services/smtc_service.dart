// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Shashwat Kushwaha

import 'dart:async';
import 'dart:io';

import 'package:smtc_windows/smtc_windows.dart';

import 'package:shash_music/data/models/track.dart';
import 'package:shash_music/services/app_logger.dart';

/// Platform-neutral media controls interface (SMTC on Windows).
abstract class MediaControlsService {
  void updateTrack(Track? track);
  void updatePlaybackState(bool isPlaying);
  void dispose();
}

/// Windows System Media Transport Controls (SMTC) & global media key handler.
class WindowsSmtcService implements MediaControlsService {
  WindowsSmtcService({
    required void Function() onPlay,
    required void Function() onPause,
    required void Function() onNext,
    required void Function() onPrevious,
  }) {
    if (!Platform.isWindows) return;
    try {
      _smtc = SMTCWindows(
        config: const SMTCConfig(
          fastForwardEnabled: false,
          nextEnabled: true,
          pauseEnabled: true,
          playEnabled: true,
          rewindEnabled: false,
          prevEnabled: true,
          stopEnabled: true,
        ),
      );
      _buttonSub = _smtc!.buttonPressStream.listen((button) {
        switch (button) {
          case PressedButton.play:
            onPlay();
          case PressedButton.pause:
            onPause();
          case PressedButton.next:
            onNext();
          case PressedButton.previous:
            onPrevious();
          default:
            break;
        }
      });
    } catch (e, st) {
      AppLogger.log('SMTC init failed', e, st);
    }
  }

  SMTCWindows? _smtc;
  StreamSubscription<PressedButton>? _buttonSub;

  @override
  void updateTrack(Track? track) {
    final smtc = _smtc;
    if (smtc == null) return;
    try {
      if (track == null) {
        smtc.clearMetadata();
        return;
      }
      smtc.updateMetadata(
        MusicMetadata(
          title: track.title,
          artist: track.artist,
          album: track.album ?? '',
          thumbnail: track.coverPath,
        ),
      );
    } catch (e) {
      AppLogger.log('SMTC updateTrack failed', e);
    }
  }

  @override
  void updatePlaybackState(bool isPlaying) {
    final smtc = _smtc;
    if (smtc == null) return;
    try {
      smtc.setPlaybackStatus(
        isPlaying ? PlaybackStatus.playing : PlaybackStatus.paused,
      );
    } catch (e) {
      AppLogger.log('SMTC updatePlaybackState failed', e);
    }
  }

  @override
  void dispose() {
    _buttonSub?.cancel();
    _smtc?.dispose();
  }
}
