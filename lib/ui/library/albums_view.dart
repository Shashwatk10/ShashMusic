// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Shashwat Kushwaha

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shash_music/core/motion.dart';
import 'package:shash_music/data/models/album.dart';
import 'package:shash_music/platform/platform_bridge.dart';
import 'package:shash_music/services/cover_service.dart';
import 'package:shash_music/services/library_service.dart';
import 'package:shash_music/services/playback_service.dart';
import 'package:shash_music/services/scanner_service.dart';
import 'package:shash_music/services/settings_service.dart';
import 'package:shash_music/ui/library/album_page.dart';
import 'package:shash_music/ui/library/library_toolbar.dart';
import 'package:shash_music/ui/widgets/app_interactive.dart';
import 'package:shash_music/ui/widgets/cover_image.dart';

/// Grid view of album cards for the ALBUMS tab.
class AlbumsView extends StatefulWidget {
  const AlbumsView({super.key, this.searchQuery = ''});

  final String searchQuery;

  @override
  State<AlbumsView> createState() => _AlbumsViewState();
}

class _AlbumsViewState extends State<AlbumsView>
    with AutomaticKeepAliveClientMixin {
  List<Album> _albums = [];
  List<Album> _visible = [];
  bool _loading = true;
  String _sortBy = 'Title';
  bool _ascending = true;
  late ScannerService _scanner;
  bool _wasScanning = false;
  final ScrollController _scrollController = ScrollController();
  int _lastPrecacheIndex = -1;
  Timer? _precacheTimer;
  int _loadGen = 0;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    final settings = context.read<SettingsService>();
    _sortBy = settings.getTabSort('albums', 'Date Added');
    _ascending = settings.getTabAscending('albums');
    _scanner = context.read<ScannerService>();
    _wasScanning = _scanner.isScanning;
    _scanner.addListener(_onScannerChanged);
    _scrollController.addListener(_onScroll);
    _loadAlbums();
  }

  @override
  void didUpdateWidget(covariant AlbumsView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.searchQuery != oldWidget.searchQuery) {
      setState(() => _visible = _sorted(_albums));
    }
  }

  @override
  void dispose() {
    _precacheTimer?.cancel();
    _scrollController.dispose();
    _scanner.removeListener(_onScannerChanged);
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollController.hasClients || _visible.isEmpty) return;
    _precacheTimer?.cancel();
    _precacheTimer = Timer(const Duration(milliseconds: 120), () {
      if (!mounted || !_scrollController.hasClients || _visible.isEmpty) return;
      final approxRow = (_scrollController.offset / 240).floor();
      final startIdx = (approxRow * 5).clamp(0, _visible.length);
      if ((startIdx - _lastPrecacheIndex).abs() < 4) return;
      _lastPrecacheIndex = startIdx;
      final end = (startIdx + 4).clamp(0, _visible.length);
      for (var i = startIdx; i < end; i++) {
        CoverThumbnailService.precache(
          context,
          _visible[i].coverPath,
          targetWidth: 400,
        );
      }
    });
  }

  void _onScannerChanged() {
    if (_wasScanning && !_scanner.isScanning) {
      _loadAlbums();
    }
    _wasScanning = _scanner.isScanning;
    if (mounted) setState(() {});
  }

  Future<void> _loadAlbums() async {
    final gen = ++_loadGen;
    final list = await context.read<LibraryService>().getAlbums();
    if (!mounted || gen != _loadGen) return;
    setState(() {
      _albums = List<Album>.unmodifiable(list);
      _visible = _sorted(_albums);
      _loading = false;
    });
  }

  List<Album> _sorted(List<Album> input) {
    final q = widget.searchQuery.trim().toLowerCase();
    final list = q.isEmpty
        ? List<Album>.from(input)
        : input
            .where((a) =>
                a.title.toLowerCase().contains(q) ||
                (a.artist ?? '').toLowerCase().contains(q))
            .toList();
    list.sort((a, b) {
      var cmp = switch (_sortBy) {
        'Year' => (a.year ?? 0).compareTo(b.year ?? 0),
        'Date Added' => (a.dateAdded ?? DateTime.fromMillisecondsSinceEpoch(0))
            .compareTo(b.dateAdded ?? DateTime.fromMillisecondsSinceEpoch(0)),
        _ => a.title.toLowerCase().compareTo(b.title.toLowerCase()),
      };
      if (cmp == 0) {
        cmp = a.title.toLowerCase().compareTo(b.title.toLowerCase());
      }
      if (cmp == 0) {
        cmp = a.id.compareTo(b.id);
      }
      return _ascending ? cmp : -cmp;
    });
    return List<Album>.unmodifiable(list);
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
              sortOptions: const ['Year', 'A-Z', 'Date Added'],
              selectedSort: _sortBy,
              ascending: _ascending,
              onPlayAll: () => _playAll(shuffle: false),
              onShuffle: () => _playAll(shuffle: true),
              onSortChanged: (v) {
                context.read<SettingsService>().setTabSort('albums', v);
                setState(() {
                  _sortBy = v;
                  _visible = _sorted(_albums);
                  _lastPrecacheIndex = -1;
                });
                if (_scrollController.hasClients) {
                  _scrollController.jumpTo(0);
                }
              },
              onOrderChanged: (asc) {
                context.read<SettingsService>().setTabAscending('albums', asc);
                setState(() {
                  _ascending = asc;
                  _visible = _sorted(_albums);
                  _lastPrecacheIndex = -1;
                });
                if (_scrollController.hasClients) {
                  _scrollController.jumpTo(0);
                }
              },
            ),
            if (isScanning) const LinearProgressIndicator(minHeight: 2),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : visible.isEmpty
                      ? EmptyLibraryState(
                          message: 'No albums found.\nAdd a music folder to scan.',
                          onAddFolder: _addFolderAndScan,
                        )
                      : GridView.builder(
                          controller: _scrollController,
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 72),
                          gridDelegate:
                              const SliverGridDelegateWithMaxCrossAxisExtent(
                            maxCrossAxisExtent: 200,
                            mainAxisSpacing: 16,
                            crossAxisSpacing: 16,
                            childAspectRatio: 0.78,
                          ),
                          itemCount: visible.length,
                          itemBuilder: (context, index) {
                            final album = visible[index];
                            return _AlbumCard(
                              key: ValueKey(album.id),
                              album: album,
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
            heroTag: 'rescan_albums',
            tooltip: 'Rescan library',
            onPressed: isScanning ? null : _rescan,
            child: const Icon(Icons.refresh),
          ),
        ),
      ],
    );
  }
}

class _AlbumCard extends StatelessWidget {
  const _AlbumCard({super.key, required this.album});

  final Album album;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Card(
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: InkWell(
        mouseCursor: SystemMouseCursors.click,
        hoverDuration: AppInteractive.hoverFadeDuration,
        hoverColor: AppInteractive.hoverOverlay(colorScheme),
        highlightColor: AppInteractive.pressedOverlay(colorScheme),
        onTap: () {
          Navigator.of(context).push(
            AppMotion.containerTransformRoute<void>(
              context,
              sourceRect: AppMotion.globalBoundsOf(context),
              builder: (_) => AlbumPage(album: album),
            ),
          );
        },
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: CoverImage(
                coverPath: album.coverPath,
                cacheWidth: 400,
                iconSize: 48,
              ),
            ),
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
}
