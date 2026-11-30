// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Shashwat Kushwaha

import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shash_music/data/models/track.dart';
import 'package:shash_music/services/library_service.dart';
import 'package:shash_music/services/scanner_service.dart';

/// List/table view of tracks for the TRACKS tab.
class TracksView extends StatefulWidget {
  const TracksView({super.key});

  @override
  State<TracksView> createState() => _TracksViewState();
}

class _TracksViewState extends State<TracksView> {
  late Future<List<Track>> _tracksFuture;

  @override
  void initState() {
    super.initState();
    _loadTracks();
  }

  void _loadTracks() {
    _tracksFuture = context.read<LibraryService>().getTracks();
  }

  void _rescan() {
    context.read<ScannerService>().scanAll();
    setState(_loadTracks);
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Stack(
      children: [
        Column(
          children: [
            // Toolbar — mirrors AlbumsView.
            _Toolbar(),

            // Header row.
            _HeaderRow(),

            // Track list.
            Expanded(
              child: FutureBuilder<List<Track>>(
                future: _tracksFuture,
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator());
                  }

                  final tracks = snapshot.data ?? [];
                  if (tracks.isEmpty) {
                    return Center(
                      child: Text(
                        'No tracks found.\nAdd folders in Settings.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: colorScheme.onSurface.withValues(alpha: 0.5),
                          fontSize: 14,
                        ),
                      ),
                    );
                  }

                  return ListView.builder(
                    itemCount: tracks.length,
                    itemExtent: 52,
                    itemBuilder: (context, index) =>
                        _TrackRow(track: tracks[index]),
                  );
                },
              ),
            ),
          ],
        ),

        // Floating rescan FAB.
        Positioned(
          bottom: 16,
          right: 16,
          child: FloatingActionButton.small(
            heroTag: 'rescan_tracks',
            tooltip: 'Rescan library',
            onPressed: _rescan,
            child: const Icon(Icons.refresh),
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Toolbar (same as AlbumsView)
// ---------------------------------------------------------------------------

class _Toolbar extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: [
          FilledButton.icon(
            icon: const Icon(Icons.play_arrow, size: 18),
            label: const Text('Play all'),
            onPressed: () {
              // TODO: Play all tracks.
            },
          ),
          const SizedBox(width: 8),
          FilledButton.tonalIcon(
            icon: const Icon(Icons.shuffle, size: 18),
            label: const Text('Shuffle'),
            onPressed: () {
              // TODO: Shuffle all.
            },
          ),
          const Spacer(),
          _SortDropdown(
            label: 'Sort by',
            items: const ['Title', 'Artist', 'Album', 'Year', 'Date added'],
          ),
          const SizedBox(width: 8),
          _SortDropdown(
            label: 'Order',
            items: const ['Ascending', 'Descending'],
          ),
        ],
      ),
    );
  }
}

class _SortDropdown extends StatefulWidget {
  const _SortDropdown({required this.label, required this.items});

  final String label;
  final List<String> items;

  @override
  State<_SortDropdown> createState() => _SortDropdownState();
}

class _SortDropdownState extends State<_SortDropdown> {
  late String _selected;

  @override
  void initState() {
    super.initState();
    _selected = widget.items.first;
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          '${widget.label}: ',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        DropdownButton<String>(
          value: _selected,
          isDense: true,
          underline: const SizedBox.shrink(),
          style: Theme.of(context).textTheme.bodySmall,
          items: widget.items
              .map((e) => DropdownMenuItem(value: e, child: Text(e)))
              .toList(),
          onChanged: (v) {
            if (v != null) setState(() => _selected = v);
          },
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Header row
// ---------------------------------------------------------------------------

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
          const SizedBox(width: 48), // cover placeholder
          Expanded(flex: 3, child: Text('Title', style: style)),
          Expanded(flex: 2, child: Text('Artists', style: style)),
          Expanded(flex: 2, child: Text('Album', style: style)),
          Expanded(flex: 1, child: Text('Genres', style: style)),
          SizedBox(width: 50, child: Text('Year', style: style)),
          const SizedBox(width: 40), // menu column
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Track row (52 px)
// ---------------------------------------------------------------------------

class _TrackRow extends StatelessWidget {
  const _TrackRow({required this.track});

  final Track track;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return InkWell(
      onTap: () {
        // TODO: Play this track.
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(
          children: [
            // Small cover (40x40).
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: SizedBox(
                width: 40,
                height: 40,
                child: _buildCover(colorScheme),
              ),
            ),
            const SizedBox(width: 8),
            // Title.
            Expanded(
              flex: 3,
              child: Text(
                track.title,
                style: theme.textTheme.bodyMedium,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            // Artist.
            Expanded(
              flex: 2,
              child: Text(
                track.artist,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colorScheme.primary,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            // Album.
            Expanded(
              flex: 2,
              child: Text(
                track.album ?? '',
                style: theme.textTheme.bodySmall,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            // Genre.
            Expanded(
              flex: 1,
              child: Text(
                track.genre ?? '',
                style: theme.textTheme.bodySmall,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            // Year.
            SizedBox(
              width: 50,
              child: Text(
                track.year?.toString() ?? '',
                style: theme.textTheme.bodySmall,
              ),
            ),
            // Three-dot menu.
            SizedBox(
              width: 40,
              child: IconButton(
                icon: const Icon(Icons.more_vert, size: 18),
                tooltip: 'More options',
                onPressed: () {
                  // TODO: Show track menu.
                },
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
        errorBuilder: (_, __, ___) => _placeholder(cs),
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
