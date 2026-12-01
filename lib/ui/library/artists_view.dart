// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Shashwat Kushwaha

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:shash_music/core/motion.dart';
import 'package:shash_music/data/models/artist.dart';
import 'package:shash_music/platform/platform_bridge.dart';
import 'package:shash_music/services/library_service.dart';
import 'package:shash_music/services/playback_service.dart';
import 'package:shash_music/services/scanner_service.dart';
import 'package:shash_music/services/settings_service.dart';
import 'package:shash_music/ui/library/artist_genre_page.dart';
import 'package:shash_music/ui/library/library_toolbar.dart';

/// Grid view of circular artist cards for the ARTISTS tab (`05-artists.png`).
class ArtistsView extends StatefulWidget {
  const ArtistsView({super.key, this.searchQuery = ''});

  final String searchQuery;

  @override
  State<ArtistsView> createState() => _ArtistsViewState();
}

class _ArtistsViewState extends State<ArtistsView>
    with AutomaticKeepAliveClientMixin {
  List<Artist> _artists = [];
  List<Artist> _visible = [];
  bool _loading = true;
  String _sortBy = 'A to Z';
  bool _ascending = true;
  late ScannerService _scanner;
  bool _wasScanning = false;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    final settings = context.read<SettingsService>();
    _sortBy = settings.getTabSort('artists', 'A to Z');
    _ascending = settings.getTabAscending('artists');
    _scanner = context.read<ScannerService>();
    _wasScanning = _scanner.isScanning;
    _scanner.addListener(_onScannerChanged);
    _load();
  }

  @override
  void didUpdateWidget(covariant ArtistsView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.searchQuery != oldWidget.searchQuery) {
      setState(() => _visible = _sorted(_artists));
    }
  }

  @override
  void dispose() {
    _scanner.removeListener(_onScannerChanged);
    super.dispose();
  }

  void _onScannerChanged() {
    if (_wasScanning && !_scanner.isScanning) _load();
    _wasScanning = _scanner.isScanning;
    if (mounted) setState(() {});
  }

  Future<void> _load() async {
    final list = await context.read<LibraryService>().getArtists();
    if (!mounted) return;
    setState(() {
      _artists = list;
      _visible = _sorted(list);
      _loading = false;
    });
  }

  List<Artist> _sorted(List<Artist> input) {
    final q = widget.searchQuery.trim().toLowerCase();
    final filtered = q.isEmpty
        ? List<Artist>.from(input)
        : input.where((a) => a.name.toLowerCase().contains(q)).toList();

    filtered.sort((a, b) {
      final cmp = switch (_sortBy) {
        'Tracks' => a.trackCount.compareTo(b.trackCount),
        'Albums' => a.albumCount.compareTo(b.albumCount),
        _ => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
      };
      return _ascending ? cmp : -cmp;
    });
    return filtered;
  }

  Future<void> _addFolderAndScan() async {
    final folder = await PlatformBridge.instance.pickFolder();
    if (folder == null || !mounted) return;
    context.read<SettingsService>().addLibraryFolder(folder);
    await _scanner.scan();
  }

  Future<void> _playAll({bool shuffle = false}) async {
    final tracks = await context.read<LibraryService>().getTracks();
    if (tracks.isEmpty || !mounted) return;
    final playback = context.read<PlaybackService>();
    if (shuffle) {
      await playback.playShuffled(tracks);
    } else {
      await playback.playAll(tracks);
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final isScanning = context.watch<ScannerService>().isScanning;
    final visible = _visible;

    return Stack(
      children: [
        Column(
          children: [
            LibraryToolbar(
              sortOptions: const ['A to Z', 'Tracks', 'Albums'],
              selectedSort: _sortBy,
              ascending: _ascending,
              onPlayAll: () => _playAll(shuffle: false),
              onShuffle: () => _playAll(shuffle: true),
              onSortChanged: (v) {
                context.read<SettingsService>().setTabSort('artists', v);
                setState(() {
                  _sortBy = v;
                  _visible = _sorted(_artists);
                });
              },
              onOrderChanged: (asc) {
                context.read<SettingsService>().setTabAscending('artists', asc);
                setState(() {
                  _ascending = asc;
                  _visible = _sorted(_artists);
                });
              },
            ),
            if (isScanning) const LinearProgressIndicator(minHeight: 2),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : visible.isEmpty
                      ? EmptyLibraryState(
                          message: 'No artists found.\nAdd a music folder to scan.',
                          onAddFolder: _addFolderAndScan,
                        )
                      : GridView.builder(
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 72),
                          gridDelegate:
                              const SliverGridDelegateWithMaxCrossAxisExtent(
                            maxCrossAxisExtent: 170,
                            mainAxisSpacing: 16,
                            crossAxisSpacing: 16,
                            childAspectRatio: 0.82,
                          ),
                          itemCount: visible.length,
                          itemBuilder: (ctx, i) {
                            final artist = visible[i];
                            return Builder(
                              builder: (cardCtx) => InkWell(
                                borderRadius: BorderRadius.circular(12),
                                mouseCursor: SystemMouseCursors.click,
                                hoverDuration: const Duration(milliseconds: 120),
                                onTap: () => Navigator.of(context).push(
                                  AppMotion.containerTransformRoute<void>(
                                    context,
                                    sourceRect: AppMotion.globalBoundsOf(cardCtx),
                                    builder: (_) => ArtistGenrePage.artist(
                                      artistName: artist.name,
                                      artistId: artist.id,
                                      imagePath: artist.imagePath,
                                    ),
                                  ),
                                ),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  CircleAvatar(
                                    radius: 56,
                                    backgroundColor: Theme.of(context)
                                        .colorScheme
                                        .surfaceContainerHighest,
                                    backgroundImage: artist.imagePath != null &&
                                            File(artist.imagePath!).existsSync()
                                        ? FileImage(File(artist.imagePath!))
                                        : null,
                                    child: artist.imagePath == null
                                        ? Icon(
                                            Icons.person_outline,
                                            size: 44,
                                            color: Theme.of(context)
                                                .colorScheme
                                                .onSurface
                                                .withValues(alpha: 0.7),
                                          )
                                        : null,
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    artist.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    textAlign: TextAlign.center,
                                    style:
                                        Theme.of(context).textTheme.bodyMedium,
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
        Positioned(
          bottom: 16,
          right: 16,
          child: FloatingActionButton.small(
            heroTag: 'rescan_artists',
            tooltip: 'Rescan library',
            onPressed: isScanning ? null : _scanner.scan,
            child: const Icon(Icons.refresh),
          ),
        ),
      ],
    );
  }
}
