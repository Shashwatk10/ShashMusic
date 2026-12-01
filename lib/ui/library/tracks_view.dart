// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Shashwat Kushwaha

import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shash_music/data/models/track.dart';
import 'package:shash_music/platform/platform_bridge.dart';
import 'package:shash_music/services/library_service.dart';
import 'package:shash_music/services/playback_service.dart';
import 'package:shash_music/services/queue_service.dart';
import 'package:shash_music/services/scanner_service.dart';
import 'package:shash_music/services/settings_service.dart';
import 'package:shash_music/ui/library/library_toolbar.dart';
import 'package:shash_music/ui/library/track_menu.dart';

/// List/table view of tracks for the TRACKS tab.
class TracksView extends StatefulWidget {
  const TracksView({super.key, this.searchQuery = ''});

  final String searchQuery;

  @override
  State<TracksView> createState() => _TracksViewState();
}

class _TracksViewState extends State<TracksView> {
  List<Track> _tracks = [];
  bool _loading = true;
  String _sortBy = 'Title';
  bool _ascending = true;
  late ScannerService _scanner;
  bool _wasScanning = false;

  @override
  void initState() {
    super.initState();
    final settings = context.read<SettingsService>();
    _sortBy = settings.getTabSort('tracks', 'Title');
    _ascending = settings.getTabAscending('tracks');
    _scanner = context.read<ScannerService>();
    _wasScanning = _scanner.isScanning;
    _scanner.addListener(_onScannerChanged);
    _loadTracks();
  }

  @override
  void dispose() {
    _scanner.removeListener(_onScannerChanged);
    super.dispose();
  }

  void _onScannerChanged() {
    if (_wasScanning && !_scanner.isScanning) {
      _loadTracks();
    }
    _wasScanning = _scanner.isScanning;
    if (mounted) setState(() {});
  }

  Future<void> _loadTracks() async {
    final list = await context.read<LibraryService>().getTracks();
    if (!mounted) return;
    setState(() {
      _tracks = _sorted(list);
      _loading = false;
    });
  }

  List<Track> _sorted(List<Track> input) {
    final q = widget.searchQuery.trim().toLowerCase();
    final list = q.isEmpty
        ? List<Track>.from(input)
        : input
            .where((t) =>
                t.title.toLowerCase().contains(q) ||
                t.artist.toLowerCase().contains(q) ||
                (t.album ?? '').toLowerCase().contains(q) ||
                (t.genre ?? '').toLowerCase().contains(q))
            .toList();
    list.sort((a, b) {
      final cmp = switch (_sortBy) {
        'Artist' => a.artist.toLowerCase().compareTo(b.artist.toLowerCase()),
        'Album' => (a.album ?? '').toLowerCase().compareTo((b.album ?? '').toLowerCase()),
        'Year' => (a.year ?? 0).compareTo(b.year ?? 0),
        'Date added' => a.dateAdded.compareTo(b.dateAdded),
        _ => a.title.toLowerCase().compareTo(b.title.toLowerCase()),
      };
      return _ascending ? cmp : -cmp;
    });
    return list;
  }

  Future<void> _rescan() async {
    final settings = context.read<SettingsService>();
    if (settings.libraryFolders.isEmpty) {
      await _addFolderAndScan();
      return;
    }
    await _scanner.scan();
  }

  Future<void> _addFolderAndScan() async {
    final folder = await PlatformBridge.instance.pickFolder();
    if (folder == null || !mounted) return;
    context.read<SettingsService>().addLibraryFolder(folder);
    await _scanner.scan();
  }

  Future<void> _playAll({bool shuffle = false}) async {
    if (_tracks.isEmpty) return;
    final playback = context.read<PlaybackService>();
    final queue = context.read<QueueService>();
    if (shuffle) {
      queue.shuffleMode = ShuffleMode.on;
    }
    await playback.playAll(_tracks);
    if (shuffle) {
      queue.shuffle();
    }
  }

  @override
  Widget build(BuildContext context) {
    final isScanning = context.watch<ScannerService>().isScanning;
    final visible = _sorted(_tracks);

    return Stack(
      children: [
        Column(
          children: [
            LibraryToolbar(
              sortOptions: const ['Title', 'Artist', 'Album', 'Year', 'Date added'],
              selectedSort: _sortBy,
              ascending: _ascending,
              onPlayAll: () => _playAll(shuffle: false),
              onShuffle: () => _playAll(shuffle: true),
              onSortChanged: (v) {
                context.read<SettingsService>().setTabSort('tracks', v);
                setState(() {
                  _sortBy = v;
                  _tracks = _sorted(_tracks);
                });
              },
              onOrderChanged: (asc) {
                context.read<SettingsService>().setTabAscending('tracks', asc);
                setState(() {
                  _ascending = asc;
                  _tracks = _sorted(_tracks);
                });
              },
            ),
            if (isScanning) const LinearProgressIndicator(minHeight: 2),
            _HeaderRow(),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : visible.isEmpty
                      ? EmptyLibraryState(
                          message: 'No tracks found.\nAdd a music folder to scan.',
                          onAddFolder: _addFolderAndScan,
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.only(bottom: 72),
                          itemCount: visible.length,
                          itemExtent: 52,
                          itemBuilder: (context, index) => _TrackRow(
                            track: visible[index],
                            onTap: () => context
                                .read<PlaybackService>()
                                .playAll(visible, startIndex: index),
                            onChanged: _loadTracks,
                          ),
                        ),
            ),
          ],
        ),
        Positioned(
          bottom: 16,
          right: 16,
          child: FloatingActionButton.small(
            heroTag: 'rescan_tracks',
            tooltip: 'Rescan library',
            onPressed: isScanning ? null : _rescan,
            child: const Icon(Icons.refresh),
          ),
        ),
      ],
    );
  }
}

class _HeaderRow extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final style = theme.textTheme.labelSmall?.copyWith(
      fontWeight: FontWeight.bold,
      color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
    );

    return Container(
      height: 36,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(
            color: theme.colorScheme.outlineVariant.withValues(alpha: 0.3),
          ),
        ),
      ),
      child: Row(
        children: [
          const SizedBox(width: 48),
          Expanded(flex: 3, child: Text('Title', style: style)),
          Expanded(flex: 2, child: Text('Artists', style: style)),
          Expanded(flex: 2, child: Text('Album', style: style)),
          Expanded(flex: 1, child: Text('Genres', style: style)),
          SizedBox(width: 50, child: Text('Year', style: style)),
          const SizedBox(width: 40),
        ],
      ),
    );
  }
}

class _TrackRow extends StatelessWidget {
  const _TrackRow({
    required this.track,
    required this.onTap,
    required this.onChanged,
  });

  final Track track;
  final VoidCallback onTap;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return InkWell(
      onTap: onTap,
      onSecondaryTapDown: (d) => showTrackContextMenu(
        context: context,
        track: track,
        globalPosition: d.globalPosition,
        onDeleted: onChanged,
        onRefreshed: onChanged,
      ),
      onLongPress: () {
        final box = context.findRenderObject() as RenderBox?;
        final pos = box?.localToGlobal(Offset.zero) ?? Offset.zero;
        showTrackContextMenu(
          context: context,
          track: track,
          globalPosition: pos,
          onDeleted: onChanged,
          onRefreshed: onChanged,
        );
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: SizedBox(
                width: 40,
                height: 40,
                child: _buildCover(colorScheme),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              flex: 3,
              child: Text(
                track.title,
                style: theme.textTheme.bodyMedium,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            Expanded(
              flex: 2,
              child: ArtistLinks(
                artists: track.artist,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colorScheme.primary,
                ),
              ),
            ),
            Expanded(
              flex: 2,
              child: InkWell(
                onTap: MetadataNavigation.isUnknown(track.album)
                    ? null
                    : () => MetadataNavigation.openAlbumByName(
                        context, track.album),
                child: Text(
                  track.album ?? '',
                  style: theme.textTheme.bodySmall,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
            Expanded(
              flex: 1,
              child: InkWell(
                onTap: MetadataNavigation.isUnknown(track.genre)
                    ? null
                    : () =>
                        MetadataNavigation.openGenre(context, track.genre!),
                child: Text(
                  track.genre ?? '',
                  style: theme.textTheme.bodySmall,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
            SizedBox(
              width: 50,
              child: Text(
                track.year?.toString() ?? '',
                style: theme.textTheme.bodySmall,
              ),
            ),
            SizedBox(
              width: 40,
              child: Builder(
                builder: (btnCtx) => IconButton(
                  icon: const Icon(Icons.more_vert, size: 18),
                  tooltip: 'More options',
                  onPressed: () {
                    final box = btnCtx.findRenderObject() as RenderBox;
                    showTrackContextMenu(
                      context: context,
                      track: track,
                      globalPosition: box.localToGlobal(Offset.zero),
                      onDeleted: onChanged,
                      onRefreshed: onChanged,
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCover(ColorScheme cs) {
    if (track.coverPath != null && track.coverPath!.isNotEmpty) {
      return Image.file(
        File(track.coverPath!),
        fit: BoxFit.cover,
        cacheWidth: 80,
        errorBuilder: (_, _, _) => _placeholder(cs),
      );
    }
    return _placeholder(cs);
  }

  Widget _placeholder(ColorScheme cs) {
    return Container(
      color: cs.surfaceContainerHighest,
      child: Icon(
        Icons.music_note,
        size: 20,
        color: cs.onSurface.withValues(alpha: 0.3),
      ),
    );
  }
}
