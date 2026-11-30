// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Shashwat Kushwaha

import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shash_music/data/models/album.dart';
import 'package:shash_music/services/library_service.dart';
import 'package:shash_music/services/scanner_service.dart';

/// Grid view of album cards for the ALBUMS tab.
class AlbumsView extends StatefulWidget {
  const AlbumsView({super.key});

  @override
  State<AlbumsView> createState() => _AlbumsViewState();
}

class _AlbumsViewState extends State<AlbumsView> {
  late Future<List<Album>> _albumsFuture;

  @override
  void initState() {
    super.initState();
    _loadAlbums();
  }

  void _loadAlbums() {
    _albumsFuture = context.read<LibraryService>().getAlbums();
  }

  void _rescan() {
    context.read<ScannerService>().scanAll();
    setState(_loadAlbums);
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Stack(
      children: [
        Column(
          children: [
            // Toolbar.
            _Toolbar(),

            // Grid.
            Expanded(
              child: FutureBuilder<List<Album>>(
                future: _albumsFuture,
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator());
                  }

                  final albums = snapshot.data ?? [];
                  if (albums.isEmpty) {
                    return Center(
                      child: Text(
                        'No albums found.\nAdd folders in Settings.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: colorScheme.onSurface.withValues(alpha: 0.5),
                          fontSize: 14,
                        ),
                      ),
                    );
                  }

                  return GridView.builder(
                    padding: const EdgeInsets.all(16),
                    gridDelegate:
                        const SliverGridDelegateWithMaxCrossAxisExtent(
                      maxCrossAxisExtent: 200,
                      mainAxisSpacing: 16,
                      crossAxisSpacing: 16,
                      childAspectRatio: 0.78,
                    ),
                    itemCount: albums.length,
                    itemBuilder: (context, index) =>
                        _AlbumCard(album: albums[index]),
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
            heroTag: 'rescan_albums',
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
// Toolbar
// ---------------------------------------------------------------------------

class _Toolbar extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: [
          FilledButton.icon(
            icon: const Icon(Icons.play_arrow, size: 18),
            label: const Text('Play all'),
            onPressed: () {
              // TODO: Play all albums.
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
            items: const ['Title', 'Artist', 'Year', 'Date added'],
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

// ---------------------------------------------------------------------------
// Sort dropdown
// ---------------------------------------------------------------------------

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
// Album card
// ---------------------------------------------------------------------------

class _AlbumCard extends StatelessWidget {
  const _AlbumCard({required this.album});

  final Album album;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Card(
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: InkWell(
        onTap: () {
          // TODO: Navigate to album page.
        },
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Cover.
            Expanded(
              child: _buildCover(colorScheme),
            ),
            // Title & subtitle.
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 6, 8, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    album.title,
                    style: theme.textTheme.bodyMedium
                        ?.copyWith(fontWeight: FontWeight.w600),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    _subtitle,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurface.withValues(alpha: 0.6),
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  String get _subtitle {
    final artist = album.artist ?? 'Unknown Artist';
    if (album.year != null && album.year! > 0) {
      return '$artist • ${album.year}';
    }
    return artist;
  }

  Widget _buildCover(ColorScheme cs) {
    if (album.coverPath != null && album.coverPath!.isNotEmpty) {
      return Image.file(
        File(album.coverPath!),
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
        size: 48,
        color: cs.onSurface.withValues(alpha: 0.2),
      ),
    );
  }
}
