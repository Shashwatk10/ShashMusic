// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Shashwat Kushwaha

import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/material.dart' hide RepeatMode;
import 'package:provider/provider.dart';
import 'package:shash_music/data/models/track.dart';
import 'package:shash_music/services/playback_service.dart';
import 'package:shash_music/services/queue_service.dart';
import 'package:shash_music/ui/library/track_menu.dart';
import 'package:shash_music/ui/now_playing/now_playing_screen.dart';
import 'package:shash_music/ui/widgets/audio_control_panel.dart';
import 'package:shash_music/ui/widgets/queue_dialog.dart';
import 'package:shash_music/ui/widgets/wave_seek_bar.dart';

/// Bottom playback bar (96 px tall) docked at the bottom of [AppShell].
///
/// Watches [PlaybackService] and [QueueService] via Provider and shows the
/// current track info, playback controls, seek bar, and volume controls.
class BottomPlayBar extends StatelessWidget {
  const BottomPlayBar({super.key});

  @override
  Widget build(BuildContext context) {
    final playback = context.watch<PlaybackService>();
    final queue = context.watch<QueueService>();
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Container(
      height: 96,
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainer,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.2),
            blurRadius: 8,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: playback.hasTrack
          ? _ActiveBar(playback: playback, queue: queue)
          : _EmptyBar(),
    );
  }
}

// ---------------------------------------------------------------------------
// Empty state
// ---------------------------------------------------------------------------

class _EmptyBar extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Center(
      child: Text(
        'No track playing',
        style: TextStyle(
          color: colorScheme.onSurface.withValues(alpha: 0.5),
          fontSize: 14,
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Active playback bar
// ---------------------------------------------------------------------------

class _ActiveBar extends StatelessWidget {
  const _ActiveBar({required this.playback, required this.queue});

  final PlaybackService playback;
  final QueueService queue;

  String _formatLine(Track t) {
    final codec = t.codec ?? 'Unknown';
    final bitrate = t.bitrate ?? 0;
    final sr = t.sampleRate ?? 44100;
    final khz = sr / 1000.0;
    final srStr =
        '${khz.toStringAsFixed(khz.truncateToDouble() == khz ? 0 : 1)} kHz';
    final ch = switch (t.channels) {
      1 => 'Mono',
      2 => 'Stereo',
      final n => '${n ?? 2} ch',
    };
    return '$codec • $bitrate kb/s • $srStr • $ch';
  }

  @override
  Widget build(BuildContext context) {
    final track = playback.currentTrack!;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    void openNowPlaying() {
      Navigator.of(context).push(NowPlayingScreen.route(context));
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final totalW = constraints.maxWidth;
        final centerW = (totalW * 0.44).clamp(220.0, 520.0);
        final sideW = math.max(0.0, (totalW - centerW) / 2);
        final showCover = sideW >= 160;

        return Stack(
          children: [
            // Left: cover + track info.
            Positioned(
              left: 0,
              top: 0,
              bottom: 0,
              width: sideW,
              child: Row(
                children: [
                  if (showCover) ...[
                    GestureDetector(
                      onTap: openNowPlaying,
                      child: Hero(
                        tag: 'now_playing_cover',
                        child: _CoverImage(coverPath: track.coverPath),
                      ),
                    ),
                    const SizedBox(width: 12),
                  ] else
                    const SizedBox(width: 12),
                  Expanded(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: openNowPlaying,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            track.title,
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            track.artist,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colorScheme.primary,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            _formatLine(track),
                            style: theme.textTheme.labelSmall?.copyWith(
                              color:
                                  colorScheme.onSurface.withValues(alpha: 0.6),
                              fontSize: 10,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
              ),
            ),

            // Center: transport controls + seek bar centered on the window.
            Align(
              alignment: Alignment.center,
              child: SizedBox(
                width: centerW,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        IconButton(
                          icon: Icon(
                            Icons.shuffle,
                            color: playback.isShuffle
                                ? colorScheme.primary
                                : colorScheme.onSurface.withValues(alpha: 0.7),
                            size: 20,
                          ),
                          tooltip: 'Shuffle',
                          onPressed: playback.toggleShuffle,
                        ),
                        IconButton(
                          icon: const Icon(Icons.skip_previous, size: 24),
                          tooltip: 'Previous',
                          onPressed: playback.previous,
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: SizedBox(
                            width: 44,
                            height: 44,
                            child: FilledButton(
                              style: FilledButton.styleFrom(
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                padding: EdgeInsets.zero,
                              ),
                              onPressed: playback.togglePlayPause,
                              child: Icon(
                                playback.isPlaying
                                    ? Icons.pause
                                    : Icons.play_arrow,
                                size: 28,
                              ),
                            ),
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.skip_next, size: 24),
                          tooltip: 'Next',
                          onPressed: playback.next,
                        ),
                        IconButton(
                          icon: Icon(
                            playback.repeatMode == RepeatMode.one
                                ? Icons.repeat_one
                                : Icons.repeat,
                            color: playback.repeatMode != RepeatMode.none
                                ? colorScheme.primary
                                : colorScheme.onSurface.withValues(alpha: 0.7),
                            size: 20,
                          ),
                          tooltip: 'Repeat',
                          onPressed: playback.cycleRepeatMode,
                        ),
                      ],
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: RepaintBoundary(
                        child: ValueListenableBuilder<Duration>(
                          valueListenable: playback.positionNotifier,
                          builder: (_, pos, _) => WaveSeekBar(
                            position: pos,
                            duration: playback.duration,
                            isPlaying: playback.isPlaying,
                            onSeek: playback.seekTo,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Right: playlist, queue, volume, audio panel.
            Positioned(
              right: 0,
              top: 0,
              bottom: 0,
              width: sideW,
              child: Align(
                alignment: Alignment.centerRight,
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  reverse: true,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (track.id > 0)
                        IconButton(
                          icon: const Icon(Icons.playlist_add, size: 20),
                          tooltip: 'Add to playlist',
                          onPressed: () => PlaylistPickerDialog.show(context,
                              trackId: track.id),
                        ),
                      IconButton(
                        icon: const Icon(Icons.queue_music, size: 20),
                        tooltip: 'Playlist',
                        onPressed: () => QueueDialog.show(context),
                      ),
                      if (sideW >= 220) ...[
                        Icon(
                          playback.volume == 0
                              ? Icons.volume_off
                              : playback.volume < 0.5
                                  ? Icons.volume_down
                                  : Icons.volume_up,
                          size: 18,
                          color: colorScheme.onSurface.withValues(alpha: 0.7),
                        ),
                        SizedBox(
                          width: math.min(100.0, sideW * 0.34),
                          child: SliderTheme(
                            data: SliderTheme.of(context).copyWith(
                              trackHeight: 3,
                              thumbShape: const RoundSliderThumbShape(
                                  enabledThumbRadius: 5),
                              overlayShape: const RoundSliderOverlayShape(
                                  overlayRadius: 10),
                            ),
                            child: Slider(
                              value: playback.volume,
                              onChanged: playback.setVolume,
                            ),
                          ),
                        ),
                      ],
                      IconButton(
                        icon: const Icon(Icons.speaker_outlined, size: 20),
                        tooltip: 'Audio control panel',
                        onPressed: () => AudioControlPanel.show(context),
                      ),
                      const SizedBox(width: 8),
                    ],
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

// ---------------------------------------------------------------------------
// Cover image
// ---------------------------------------------------------------------------

class _CoverImage extends StatelessWidget {
  const _CoverImage({required this.coverPath});

  final String? coverPath;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    Widget image;
    if (coverPath != null && coverPath!.isNotEmpty) {
      image = Image.file(
        File(coverPath!),
        width: 96,
        height: 96,
        fit: BoxFit.cover,
        cacheWidth: 192,
        gaplessPlayback: true,
        errorBuilder: (_, _, _) => _placeholder(colorScheme),
      );
    } else {
      image = _placeholder(colorScheme);
    }

    return ClipRRect(
      borderRadius: const BorderRadius.only(
        topRight: Radius.circular(6),
        bottomRight: Radius.circular(6),
      ),
      child: SizedBox(width: 96, height: 96, child: image),
    );
  }

  Widget _placeholder(ColorScheme cs) {
    return Container(
      width: 96,
      height: 96,
      color: cs.surfaceContainerHighest,
      child: Icon(Icons.music_note, size: 40, color: cs.onSurface.withValues(alpha: 0.3)),
    );
  }
}
