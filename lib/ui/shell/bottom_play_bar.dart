// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Shashwat Kushwaha

import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shash_music/data/models/track.dart';
import 'package:shash_music/services/playback_service.dart';
import 'package:shash_music/services/queue_service.dart';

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

  String _formatDuration(Duration d) {
    final hours = d.inHours;
    final minutes = d.inMinutes.remainder(60);
    final seconds = d.inSeconds.remainder(60);
    if (hours > 0) {
      return '$hours:${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
    }
    return '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  }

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

    return Row(
      children: [
        // Album cover — flush left, 96x96.
        _CoverImage(coverPath: track.coverPath),

        const SizedBox(width: 12),

        // Track info column.
        Expanded(
          flex: 2,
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
                  color: colorScheme.onSurface.withValues(alpha: 0.6),
                  fontSize: 10,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),

        // Playback controls.
        Expanded(
          flex: 3,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // Control buttons row.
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
                  // Play / pause — large rounded-square filled button.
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
                        onPressed: () {
                          if (playback.isPlaying) {
                            playback.pause();
                          } else {
                            playback.play();
                          }
                        },
                        child: Icon(
                          playback.isPlaying ? Icons.pause : Icons.play_arrow,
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
                      color: playback.repeatMode != RepeatMode.off
                          ? colorScheme.primary
                          : colorScheme.onSurface.withValues(alpha: 0.7),
                      size: 20,
                    ),
                    tooltip: 'Repeat',
                    onPressed: playback.cycleRepeatMode,
                  ),
                ],
              ),
              // Seek bar.
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Row(
                  children: [
                    Text(
                      _formatDuration(playback.position),
                      style: theme.textTheme.labelSmall?.copyWith(fontSize: 10),
                    ),
                    Expanded(
                      child: SliderTheme(
                        data: SliderTheme.of(context).copyWith(
                          trackHeight: 3,
                          thumbShape: const RoundSliderThumbShape(
                              enabledThumbRadius: 6),
                          overlayShape: const RoundSliderOverlayShape(
                              overlayRadius: 12),
                        ),
                        child: Slider(
                          value: playback.position.inMilliseconds
                              .toDouble()
                              .clamp(
                                  0,
                                  playback.duration.inMilliseconds
                                      .toDouble()
                                      .clamp(1, double.infinity)),
                          max: playback.duration.inMilliseconds
                              .toDouble()
                              .clamp(1, double.infinity),
                          onChanged: (v) {
                            playback
                                .seekTo(Duration(milliseconds: v.toInt()));
                          },
                        ),
                      ),
                    ),
                    Text(
                      _formatDuration(playback.duration),
                      style: theme.textTheme.labelSmall?.copyWith(fontSize: 10),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),

        // Right controls: add-to-playlist, queue, volume.
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              icon: const Icon(Icons.playlist_add, size: 20),
              tooltip: 'Add to playlist',
              onPressed: () {
                // TODO: Show playlist picker.
              },
            ),
            IconButton(
              icon: const Icon(Icons.queue_music, size: 20),
              tooltip: 'Queue',
              onPressed: () {
                // TODO: Open queue panel.
              },
            ),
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
              width: 100,
              child: SliderTheme(
                data: SliderTheme.of(context).copyWith(
                  trackHeight: 3,
                  thumbShape:
                      const RoundSliderThumbShape(enabledThumbRadius: 5),
                  overlayShape:
                      const RoundSliderOverlayShape(overlayRadius: 10),
                ),
                child: Slider(
                  value: playback.volume,
                  onChanged: playback.setVolume,
                ),
              ),
            ),
            const SizedBox(width: 8),
          ],
        ),
      ],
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
        errorBuilder: (_, __, ___) => _placeholder(colorScheme),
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
