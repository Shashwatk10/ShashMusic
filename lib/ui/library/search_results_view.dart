// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Shashwat Kushwaha

import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:shash_music/core/motion.dart';
import 'package:shash_music/data/models/album.dart';
import 'package:shash_music/data/models/artist.dart';
import 'package:shash_music/data/models/track.dart';
import 'package:shash_music/services/library_service.dart';
import 'package:shash_music/services/playback_service.dart';
import 'package:shash_music/ui/library/album_page.dart';
import 'package:shash_music/ui/library/artist_genre_page.dart';
import 'package:shash_music/ui/library/track_menu.dart';
import 'package:shash_music/ui/widgets/app_interactive.dart';
import 'package:shash_music/ui/widgets/cover_image.dart';

/// Unified search results view (`reference/34-harmonoid-search-header.png`)
/// displayed over the current library tab while typing in the search bar.
class SearchResultsView extends StatefulWidget {
  const SearchResultsView({super.key, required this.query});

  final String query;

  @override
  State<SearchResultsView> createState() => _SearchResultsViewState();
}

class _SearchResultsViewState extends State<SearchResultsView> {
  List<Album> _albums = [];
  List<Artist> _artists = [];
  List<Track> _tracks = [];
  bool _loading = true;
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    _runSearch();
  }

  @override
  void didUpdateWidget(covariant SearchResultsView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.query != oldWidget.query) {
      _runSearch();
    }
  }

  Future<void> _runSearch() async {
    final q = widget.query.trim();
    if (q.isEmpty) return;
    final gen = ++_generation;
    setState(() => _loading = true);

    final res = await context.read<LibraryService>().searchAll(q);
    if (!mounted || gen != _generation) return;
    setState(() {
      _albums = res.albums;
      _artists = res.artists;
      _tracks = res.tracks;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    if (_loading && _albums.isEmpty && _artists.isEmpty && _tracks.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }

    if (!_loading && _albums.isEmpty && _artists.isEmpty && _tracks.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.search_off,
              size: 56,
              color: cs.onSurface.withValues(alpha: 0.25),
            ),
            const SizedBox(height: 12),
            Text(
              'No results for "${widget.query.trim()}"',
              style: theme.textTheme.titleMedium?.copyWith(
                color: cs.onSurface.withValues(alpha: 0.65),
              ),
            ),
          ],
        ),
      );
    }

    return CustomScrollView(
      slivers: [
        if (_albums.isNotEmpty) ...[
          _sectionHeader(context, 'Albums'),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
            sliver: SliverToBoxAdapter(
              child: Wrap(
                spacing: 16,
                runSpacing: 16,
                children: [
                  for (final album in _albums) _SearchAlbumCard(album: album),
                ],
              ),
            ),
          ),
        ],
        if (_artists.isNotEmpty) ...[
          _sectionHeader(context, 'Artists'),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
            sliver: SliverToBoxAdapter(
              child: Wrap(
                spacing: 20,
                runSpacing: 16,
                children: [
                  for (final artist in _artists)
                    _SearchArtistCard(artist: artist),
                ],
              ),
            ),
          ),
        ],
        if (_tracks.isNotEmpty) ...[
          _sectionHeader(context, 'Tracks'),
          SliverToBoxAdapter(
            child: _SearchTracksTable(
              tracks: _tracks,
              onChanged: _runSearch,
            ),
          ),
        ],
        const SliverPadding(padding: EdgeInsets.only(bottom: 32)),
      ],
    );
  }

  Widget _sectionHeader(BuildContext context, String title) {
    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      sliver: SliverToBoxAdapter(
        child: Text(
          title,
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
        ),
      ),
    );
  }
}

class _SearchAlbumCard extends StatelessWidget {
  const _SearchAlbumCard({required this.album});

  final Album album;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final artist = album.artist ?? 'Unknown Artist';
    final sub =
        album.year != null && album.year! > 0 ? '$artist • ${album.year}' : artist;

    return SizedBox(
      width: 170,
      height: 225,
      child: Card(
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        child: InkWell(
          mouseCursor: SystemMouseCursors.click,
          hoverDuration: AppInteractive.hoverFadeDuration,
          hoverColor: AppInteractive.hoverOverlay(cs),
          highlightColor: AppInteractive.pressedOverlay(cs),
          onTap: () => Navigator.of(context).push(
            AppMotion.containerTransformRoute<void>(
              context,
              sourceRect: AppMotion.globalBoundsOf(context),
              builder: (_) => AlbumPage(album: album),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: CoverImage(
                  coverPath: album.coverPath,
                  cacheWidth: 340,
                  iconSize: 40,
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
                      sub,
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
      ),
    );
  }
}

class _SearchArtistCard extends StatelessWidget {
  const _SearchArtistCard({required this.artist});

  final Artist artist;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return SizedBox(
      width: 128,
      child: Builder(
        builder: (cardCtx) => InkWell(
          borderRadius: BorderRadius.circular(12),
          mouseCursor: SystemMouseCursors.click,
          hoverDuration: AppInteractive.hoverFadeDuration,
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
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircleAvatar(
                  radius: 52,
                  backgroundColor: cs.surfaceContainerHighest,
                  backgroundImage: artist.imagePath != null &&
                          File(artist.imagePath!).existsSync()
                      ? FileImage(File(artist.imagePath!))
                      : null,
                  child: artist.imagePath == null
                      ? Icon(
                          Icons.person_outline,
                          size: 40,
                          color: cs.onSurface.withValues(alpha: 0.45),
                        )
                      : null,
                ),
                const SizedBox(height: 8),
                Text(
                  artist.name,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w500,
                      ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SearchTracksTable extends StatelessWidget {
  const _SearchTracksTable({required this.tracks, required this.onChanged});

  final List<Track> tracks;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final border = cs.outlineVariant.withValues(alpha: 0.25);
    final headerStyle = theme.textTheme.labelSmall?.copyWith(
      fontWeight: FontWeight.w600,
      color: cs.onSurface.withValues(alpha: 0.65),
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final w = math.max(constraints.maxWidth, 920.0);
        const cover = 52.0;
        const year = 96.0;
        const menu = 52.0;
        final flex = math.max(w - cover - year - menu, 600.0);
        final titleW = flex * 0.30;
        final artistsW = flex * 0.24;
        final albumW = flex * 0.26;
        final genresW = flex - titleW - artistsW - albumW;

        Widget hCell(double width, Widget child) => Container(
              width: width,
              height: 36,
              alignment: Alignment.centerLeft,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                border: Border(right: BorderSide(color: border)),
              ),
              child: child,
            );

        Widget rCell(double width, Widget child) => Container(
              width: width,
              height: 52,
              alignment: Alignment.centerLeft,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                border: Border(right: BorderSide(color: border)),
              ),
              child: child,
            );

        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: SizedBox(
            width: w,
            child: Column(
              children: [
                Container(
                  height: 36,
                  decoration: BoxDecoration(
                    color: cs.surface,
                    border: Border(
                      top: BorderSide(color: border),
                      bottom: BorderSide(color: border),
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: cover,
                        height: 36,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          border: Border(right: BorderSide(color: border)),
                        ),
                        child: Icon(Icons.album,
                            size: 18,
                            color: cs.onSurface.withValues(alpha: 0.7)),
                      ),
                      hCell(titleW, Text('Title', style: headerStyle)),
                      hCell(artistsW, Text('Artists', style: headerStyle)),
                      hCell(albumW, Text('Album', style: headerStyle)),
                      hCell(genresW, Text('Genres', style: headerStyle)),
                      hCell(year, Text('Year', style: headerStyle)),
                      const SizedBox(width: menu),
                    ],
                  ),
                ),
                for (var i = 0; i < tracks.length; i++)
                  Builder(
                    builder: (ctx) {
                      final t = tracks[i];
                      final isPlaying = ctx.select<PlaybackService, bool>(
                        (p) => p.currentTrack?.filePath == t.filePath,
                      );
                      return AppInteractive(
                        isPlaying: isPlaying,
                        onTap: () => ctx
                            .read<PlaybackService>()
                            .playAll(tracks, startIndex: i),
                        onSecondaryTapDown: (d) => showTrackContextMenu(
                          context: ctx,
                          track: t,
                          globalPosition: d.globalPosition,
                          onDeleted: onChanged,
                          onRefreshed: onChanged,
                        ),
                        child: Container(
                          height: 52,
                          decoration: BoxDecoration(
                            border: Border(bottom: BorderSide(color: border)),
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: cover,
                                height: 52,
                                decoration: BoxDecoration(
                                  border: Border(right: BorderSide(color: border)),
                                ),
                                child: CoverImage(
                                  coverPath: t.coverPath,
                                  cacheWidth: 104,
                                  iconSize: 20,
                                ),
                              ),
                              rCell(
                                titleW,
                                Text(
                                  t.title,
                                  style: theme.textTheme.bodyMedium,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              rCell(
                                artistsW,
                                ArtistLinks(
                                  artists: t.artist,
                                  style: theme.textTheme.bodySmall,
                                ),
                              ),
                              rCell(
                                albumW,
                                Text(
                                  t.album ?? 'Unknown Album',
                                  style: theme.textTheme.bodySmall,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              rCell(
                                genresW,
                                Text(
                                  t.genre ?? 'Unknown Genre',
                                  style: theme.textTheme.bodySmall,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              rCell(
                                year,
                                Text(
                                  t.year?.toString() ?? '',
                                  style: theme.textTheme.bodySmall,
                                ),
                              ),
                              SizedBox(
                                width: menu,
                                height: 52,
                                child: Builder(
                                  builder: (btnCtx) => IconButton(
                                    icon: const Icon(Icons.more_vert, size: 18),
                                    tooltip: 'More options',
                                    onPressed: () {
                                      final box =
                                          btnCtx.findRenderObject() as RenderBox;
                                      showTrackContextMenu(
                                        context: ctx,
                                        track: t,
                                        globalPosition:
                                            box.localToGlobal(Offset.zero),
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
                    },
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}
