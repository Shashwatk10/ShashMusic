// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Shashwat Kushwaha

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:shash_music/data/database.dart';
import 'package:shash_music/data/models/album.dart';
import 'package:shash_music/data/models/track.dart';
import 'package:shash_music/platform/platform_bridge.dart';
import 'package:shash_music/services/library_service.dart';
import 'package:shash_music/services/playback_service.dart';
import 'package:shash_music/services/queue_service.dart';
import 'package:shash_music/ui/library/track_menu.dart';
import 'package:shash_music/ui/widgets/app_interactive.dart';
import 'package:shash_music/ui/shell/bottom_play_bar.dart';

/// Album detail page showing cover art, metadata, and track list.
class AlbumPage extends StatefulWidget {
  const AlbumPage({super.key, required this.album});

  final Album album;

  @override
  State<AlbumPage> createState() => _AlbumPageState();
}

class _AlbumPageState extends State<AlbumPage> {
  List<Track> _tracks = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final list = await context.read<LibraryService>().getAlbumTracks(widget.album.id);
    if (mounted) {
      setState(() {
        _tracks = list;
        _loading = false;
      });
    }
  }

  Future<void> _deleteAlbum() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete album?'),
        content: Text(
          'Move all ${_tracks.length} tracks of "${widget.album.title}" to the Recycle Bin?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final db = context.read<AppDatabase>();
    for (final t in _tracks) {
      final ok = await PlatformBridge.instance.moveToTrash(t.filePath);
      if (ok) db.deleteTrackByPath(t.filePath);
    }
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Scaffold(
      body: Column(
        children: [
          // Top bar with Back, Add to Now Playing, Delete
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
            child: Row(
              children: [
                IconButton(
                  icon: const Icon(Icons.arrow_back),
                  tooltip: 'Back',
                  onPressed: () => Navigator.of(context).pop(),
                ),
                const Spacer(),
                IconButton(
                  icon: const Icon(Icons.playlist_add),
                  tooltip: 'Add to now playing',
                  onPressed: _tracks.isEmpty
                      ? null
                      : () {
                          final q = context.read<QueueService>();
                          for (final t in _tracks) {
                            q.addToQueue(t);
                          }
                        },
                ),
                IconButton(
                  icon: const Icon(Icons.delete_outline),
                  tooltip: 'Delete album',
                  onPressed: _tracks.isEmpty ? null : _deleteAlbum,
                ),
              ],
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Left accent card
                  Container(
                    width: 310,
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: colorScheme.primary.withValues(alpha: 0.22),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Center(
                          child: Container(
                            width: 240,
                            height: 240,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: Colors.white, width: 5),
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(5),
                              child: widget.album.coverPath != null &&
                                      widget.album.coverPath!.isNotEmpty
                                  ? Image.file(
                                      File(widget.album.coverPath!),
                                      fit: BoxFit.cover,
                                      errorBuilder: (_, _, _) =>
                                          _coverPlaceholder(colorScheme),
                                    )
                                  : _coverPlaceholder(colorScheme),
                            ),
                          ),
                        ),
                        const SizedBox(height: 24),
                        Text(
                          widget.album.title,
                          style: theme.textTheme.headlineSmall,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 6),
                        if (widget.album.artist != null)
                          ArtistLinks(
                            artists: widget.album.artist!,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: colorScheme.onSurface.withValues(alpha: 0.8),
                            ),
                          ),
                        if (widget.album.year != null && widget.album.year! > 0)
                          Text(
                            '${widget.album.year}',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colorScheme.onSurface.withValues(alpha: 0.7),
                            ),
                          ),
                        const SizedBox(height: 4),
                        Text(
                          '${_tracks.length} ${_tracks.length == 1 ? 'track' : 'tracks'}',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colorScheme.onSurface.withValues(alpha: 0.7),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 20),

                  // Right tracks table + action buttons
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Container(
                            decoration: BoxDecoration(
                              color: colorScheme.surfaceContainerLow,
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Column(
                              children: [
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 16, vertical: 12),
                                  child: Row(
                                    children: [
                                      const SizedBox(width: 36),
                                      Expanded(
                                        flex: 3,
                                        child: Text('Track',
                                            style: theme.textTheme.labelMedium),
                                      ),
                                      Expanded(
                                        flex: 2,
                                        child: Text('Artists',
                                            style: theme.textTheme.labelMedium),
                                      ),
                                      const SizedBox(width: 40),
                                    ],
                                  ),
                                ),
                                Divider(
                                  height: 1,
                                  color: colorScheme.outlineVariant
                                      .withValues(alpha: 0.3),
                                ),
                                Expanded(
                                  child: _loading
                                      ? const Center(
                                          child: CircularProgressIndicator())
                                      : ListView.builder(
                                          itemCount: _tracks.length,
                                          itemExtent: 52,
                                          itemBuilder: (ctx, i) {
                                            final t = _tracks[i];
                                            final isPlaying = ctx.select<
                                                PlaybackService, bool>(
                                              (p) =>
                                                  p.currentTrack?.filePath ==
                                                  t.filePath,
                                            );
                                            return AppInteractive(
                                              isPlaying: isPlaying,
                                              onTap: () => context
                                                  .read<PlaybackService>()
                                                  .playAll(_tracks,
                                                      startIndex: i),
                                              onSecondaryTapDown: (d) =>
                                                  showTrackContextMenu(
                                                context: context,
                                                track: t,
                                                globalPosition:
                                                    d.globalPosition,
                                                onDeleted: _load,
                                                onRefreshed: _load,
                                              ),
                                              child: Padding(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                        horizontal: 16),
                                                child: Row(
                                                  children: [
                                                    SizedBox(
                                                      width: 36,
                                                      child: Text(
                                                        '${t.trackNumber ?? (i + 1)}',
                                                        style: theme.textTheme
                                                            .bodySmall,
                                                      ),
                                                    ),
                                                    Expanded(
                                                      flex: 3,
                                                      child: Text(
                                                        t.title,
                                                        maxLines: 1,
                                                        overflow: TextOverflow
                                                            .ellipsis,
                                                      ),
                                                    ),
                                                    Expanded(
                                                      flex: 2,
                                                      child: ArtistLinks(
                                                        artists: t.artist,
                                                        style: theme.textTheme
                                                            .bodySmall
                                                            ?.copyWith(
                                                          color: colorScheme
                                                              .primary,
                                                        ),
                                                      ),
                                                    ),
                                                    SizedBox(
                                                      width: 40,
                                                      child: Builder(
                                                        builder: (btnCtx) =>
                                                            IconButton(
                                                          icon: const Icon(
                                                              Icons.more_vert,
                                                              size: 18),
                                                          tooltip:
                                                              'Track menu',
                                                          onPressed: () {
                                                            final box = btnCtx
                                                                    .findRenderObject()
                                                                as RenderBox;
                                                            final pos = box
                                                                .localToGlobal(
                                                                    Offset
                                                                        .zero);
                                                            showTrackContextMenu(
                                                              context: context,
                                                              track: t,
                                                              globalPosition:
                                                                  pos,
                                                              onDeleted: _load,
                                                              onRefreshed:
                                                                  _load,
                                                            );
                                                          },
                                                        ),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            );
                                          },
                                        ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            FilledButton.icon(
                              icon: const Icon(Icons.play_arrow, size: 18),
                              label: const Text('Play now'),
                              onPressed: _tracks.isEmpty
                                  ? null
                                  : () => context
                                      .read<PlaybackService>()
                                      .playAll(_tracks),
                            ),
                            const SizedBox(width: 8),
                            OutlinedButton.icon(
                              icon: const Icon(Icons.shuffle, size: 18),
                              label: const Text('Shuffle'),
                              onPressed: _tracks.isEmpty
                                  ? null
                                  : () => context
                                      .read<PlaybackService>()
                                      .playShuffled(_tracks),
                            ),
                            const SizedBox(width: 8),
                            OutlinedButton.icon(
                              icon: const Icon(Icons.playlist_play, size: 18),
                              label: const Text('Play next'),
                              onPressed: _tracks.isEmpty
                                  ? null
                                  : () {
                                      final q = context.read<QueueService>();
                                      for (final t in _tracks.reversed) {
                                        q.addNext(t);
                                      }
                                    },
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 96, child: BottomPlayBar()),
        ],
      ),
    );
  }

  Widget _coverPlaceholder(ColorScheme cs) => Container(
        color: cs.surfaceContainerHighest,
        child: Icon(Icons.album, size: 72, color: cs.onSurface.withValues(alpha: 0.25)),
      );
}
