// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Shashwat Kushwaha

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:shash_music/data/models/album.dart';
import 'package:shash_music/data/models/track.dart';
import 'package:shash_music/services/library_service.dart';
import 'package:shash_music/services/playback_service.dart';
import 'package:shash_music/services/queue_service.dart';
import 'package:shash_music/ui/library/album_page.dart';
import 'package:shash_music/ui/library/track_menu.dart';
import 'package:shash_music/ui/shell/bottom_play_bar.dart';

/// Shared detail page for an Artist (`06-artist-page.png`) or a Genre (5A).
class ArtistGenrePage extends StatefulWidget {
  const ArtistGenrePage.artist({
    super.key,
    required String artistName,
    int? artistId,
    this.imagePath,
  })  : title = artistName,
        _artistId = artistId,
        isGenre = false;

  const ArtistGenrePage.genre({
    super.key,
    required String genre,
  })  : title = genre,
        _artistId = null,
        imagePath = null,
        isGenre = true;

  final String title;
  final int? _artistId;
  final String? imagePath;
  final bool isGenre;

  @override
  State<ArtistGenrePage> createState() => _ArtistGenrePageState();
}

class _ArtistGenrePageState extends State<ArtistGenrePage>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  List<Album> _albums = [];
  List<Track> _tracks = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _load();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final lib = context.read<LibraryService>();
    if (widget.isGenre) {
      final albums = await lib.getAlbumsByGenre(widget.title);
      final tracks = await lib.getTracksByGenre(widget.title);
      if (mounted) {
        setState(() {
          _albums = albums;
          _tracks = tracks;
          _loading = false;
        });
      }
      return;
    }

    int? id = widget._artistId;
    if (id == null) {
      final found = await lib.getArtistByName(widget.title);
      id = found?.id;
    }
    if (id != null) {
      final albums = await lib.getArtistAlbums(id);
      final tracks = await lib.getArtistTracks(id);
      if (mounted) {
        setState(() {
          _albums = albums;
          _tracks = tracks;
          _loading = false;
        });
      }
    } else if (mounted) {
      setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Scaffold(
      body: Column(
        children: [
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
              ],
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Left accent panel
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
                        const Spacer(),
                        Center(
                          child: CircleAvatar(
                            radius: 105,
                            backgroundColor: colorScheme.surfaceContainerHighest,
                            backgroundImage: widget.imagePath != null &&
                                    File(widget.imagePath!).existsSync()
                                ? FileImage(File(widget.imagePath!))
                                : null,
                            child: widget.imagePath == null
                                ? Icon(
                                    widget.isGenre
                                        ? Icons.category_outlined
                                        : Icons.person_outline,
                                    size: 88,
                                    color: colorScheme.onSurface
                                        .withValues(alpha: 0.7),
                                  )
                                : null,
                          ),
                        ),
                        const Spacer(),
                        Text(
                          widget.title,
                          style: theme.textTheme.headlineSmall,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${_albums.length} albums & ${_tracks.length} tracks',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colorScheme.onSurface.withValues(alpha: 0.75),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 20),

                  // Right Albums / Tracks tabs + Play buttons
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
                                TabBar(
                                  controller: _tabController,
                                  tabs: const [
                                    Tab(text: 'Albums'),
                                    Tab(text: 'Tracks'),
                                  ],
                                ),
                                Expanded(
                                  child: _loading
                                      ? const Center(
                                          child: CircularProgressIndicator())
                                      : TabBarView(
                                          controller: _tabController,
                                          children: [
                                            _buildAlbumsGrid(colorScheme, theme),
                                            _buildTracksList(colorScheme, theme),
                                          ],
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
                                  : () {
                                      final q = context.read<QueueService>();
                                      q.shuffleMode = ShuffleMode.on;
                                      context
                                          .read<PlaybackService>()
                                          .playAll(_tracks);
                                      q.shuffle();
                                    },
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

  Widget _buildAlbumsGrid(ColorScheme cs, ThemeData theme) {
    if (_albums.isEmpty) {
      return const Center(child: Text('No albums'));
    }
    return GridView.builder(
      padding: const EdgeInsets.all(16),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 180,
        mainAxisSpacing: 16,
        crossAxisSpacing: 16,
        childAspectRatio: 0.78,
      ),
      itemCount: _albums.length,
      itemBuilder: (ctx, i) {
        final album = _albums[i];
        return Card(
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => AlbumPage(album: album)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: album.coverPath != null && album.coverPath!.isNotEmpty
                      ? Image.file(
                          File(album.coverPath!),
                          fit: BoxFit.cover,
                          cacheWidth: 260,
                          errorBuilder: (_, _, _) => Container(
                            color: cs.surfaceContainerHighest,
                            child: const Icon(Icons.album, size: 42),
                          ),
                        )
                      : Container(
                          color: cs.surfaceContainerHighest,
                          child: const Icon(Icons.album, size: 42),
                        ),
                ),
                Padding(
                  padding: const EdgeInsets.all(8),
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
                      Text(
                        album.year != null && album.year! > 0
                            ? '${album.artist ?? ''} • ${album.year}'
                            : (album.artist ?? ''),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: cs.onSurface.withValues(alpha: 0.6),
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
      },
    );
  }

  Widget _buildTracksList(ColorScheme cs, ThemeData theme) {
    if (_tracks.isEmpty) {
      return const Center(child: Text('No tracks'));
    }
    return ListView.builder(
      itemCount: _tracks.length,
      itemExtent: 52,
      itemBuilder: (ctx, i) {
        final t = _tracks[i];
        return InkWell(
          onTap: () =>
              context.read<PlaybackService>().playAll(_tracks, startIndex: i),
          onSecondaryTapDown: (d) => showTrackContextMenu(
            context: context,
            track: t,
            globalPosition: d.globalPosition,
            onDeleted: _load,
            onRefreshed: _load,
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Expanded(
                  flex: 3,
                  child: Text(t.title,
                      maxLines: 1, overflow: TextOverflow.ellipsis),
                ),
                Expanded(
                  flex: 2,
                  child: Text(
                    t.album ?? '',
                    style: theme.textTheme.bodySmall,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                SizedBox(
                  width: 40,
                  child: Builder(
                    builder: (btnCtx) => IconButton(
                      icon: const Icon(Icons.more_vert, size: 18),
                      tooltip: 'Track menu',
                      onPressed: () {
                        final box = btnCtx.findRenderObject() as RenderBox;
                        showTrackContextMenu(
                          context: context,
                          track: t,
                          globalPosition: box.localToGlobal(Offset.zero),
                          onDeleted: _load,
                          onRefreshed: _load,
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
    );
  }
}
