// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Shashwat Kushwaha

import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shash_music/data/models/track.dart';
import 'package:shash_music/platform/platform_bridge.dart';
import 'package:shash_music/services/cover_service.dart';
import 'package:shash_music/services/library_service.dart';
import 'package:shash_music/services/playback_service.dart';
import 'package:shash_music/services/scanner_service.dart';
import 'package:shash_music/services/settings_service.dart';
import 'package:shash_music/ui/library/library_toolbar.dart';
import 'package:shash_music/ui/library/track_menu.dart';
import 'package:shash_music/ui/widgets/cover_image.dart';

/// Table and grid views of tracks for the TRACKS tab.
class TracksView extends StatefulWidget {
  const TracksView({super.key, this.searchQuery = ''});

  final String searchQuery;

  @override
  State<TracksView> createState() => _TracksViewState();
}

class _TracksViewState extends State<TracksView>
    with AutomaticKeepAliveClientMixin {
  List<Track> _tracks = [];
  List<Track> _visible = [];
  bool _loading = true;
  String _sortBy = 'Title';
  bool _ascending = true;
  bool _gridView = false;
  final Set<int> _selectedIds = <int>{};
  late ScannerService _scanner;
  bool _wasScanning = false;
  final ScrollController _scrollController = ScrollController();
  int _lastPrecacheIndex = -1;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    final settings = context.read<SettingsService>();
    _sortBy = settings.getTabSort('tracks', 'Title');
    _ascending = settings.getTabAscending('tracks');
    _gridView = settings.tracksGridView;
    _scanner = context.read<ScannerService>();
    _wasScanning = _scanner.isScanning;
    _scanner.addListener(_onScannerChanged);
    _scrollController.addListener(_onScroll);
    _loadTracks();
  }

  @override
  void didUpdateWidget(covariant TracksView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.searchQuery != oldWidget.searchQuery) {
      setState(() => _visible = _sorted(_tracks));
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _scanner.removeListener(_onScannerChanged);
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollController.hasClients || _visible.isEmpty) return;
    final approxIdx = _gridView
        ? (_scrollController.offset / 86).floor() * 4
        : (_scrollController.offset / 52).floor();
    final startIdx = approxIdx.clamp(0, _visible.length);
    if ((startIdx - _lastPrecacheIndex).abs() < 6) return;
    _lastPrecacheIndex = startIdx;
    final end = (startIdx + 14).clamp(0, _visible.length);
    final w = _gridView ? 148 : 104;
    for (var i = startIdx; i < end; i++) {
      CoverThumbnailService.precache(context, _visible[i].coverPath, targetWidth: w);
    }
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
      _tracks = list;
      _visible = _sorted(list);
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
      var cmp = switch (_sortBy) {
        'Artist' => a.artist.toLowerCase().compareTo(b.artist.toLowerCase()),
        'Album' => (a.album ?? '').toLowerCase().compareTo((b.album ?? '').toLowerCase()),
        'Year' => (a.year ?? 0).compareTo(b.year ?? 0),
        'Date added' => a.dateAdded.compareTo(b.dateAdded),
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
    if (shuffle) {
      await playback.playShuffled(_tracks);
    } else {
      await playback.playAll(_tracks);
    }
  }

  void _toggleSelection(int id) {
    setState(() {
      if (_selectedIds.contains(id)) {
        _selectedIds.remove(id);
      } else {
        _selectedIds.add(id);
      }
    });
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
              sortOptions: const ['Title', 'Artist', 'Album', 'Year', 'Date added'],
              selectedSort: _sortBy,
              ascending: _ascending,
              onPlayAll: () => _playAll(shuffle: false),
              onShuffle: () => _playAll(shuffle: true),
              leadingSortWidget: IconButton(
                icon: Icon(
                  _gridView ? Icons.view_list_outlined : Icons.grid_view_outlined,
                  size: 18,
                ),
                tooltip: _gridView ? 'Table view' : 'Grid view',
                visualDensity: VisualDensity.compact,
                onPressed: () {
                  final next = !_gridView;
                  context.read<SettingsService>().tracksGridView = next;
                  setState(() => _gridView = next);
                },
              ),
              onSortChanged: (v) {
                context.read<SettingsService>().setTabSort('tracks', v);
                setState(() {
                  _sortBy = v;
                  _visible = _sorted(_tracks);
                });
              },
              onOrderChanged: (asc) {
                context.read<SettingsService>().setTabAscending('tracks', asc);
                setState(() {
                  _ascending = asc;
                  _visible = _sorted(_tracks);
                });
              },
            ),
            if (isScanning) const LinearProgressIndicator(minHeight: 2),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : visible.isEmpty
                      ? EmptyLibraryState(
                          message: 'No tracks found.\nAdd a music folder to scan.',
                          onAddFolder: _addFolderAndScan,
                        )
                      : _gridView
                          ? _buildGrid(visible)
                          : _buildTable(visible),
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

  Widget _buildTable(List<Track> visible) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final tableWidth = math.max(constraints.maxWidth, 920.0);
        final cols = _TableColumns.forWidth(tableWidth);

        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: SizedBox(
            width: tableWidth,
            height: constraints.maxHeight,
            child: Column(
              children: [
                _HeaderRow(cols: cols),
                Expanded(
                  child: ListView.builder(
                    controller: _scrollController,
                    padding: const EdgeInsets.only(bottom: 72),
                    itemCount: visible.length,
                    itemExtent: 52,
                    itemBuilder: (context, index) {
                      final track = visible[index];
                      return _TrackRow(
                        track: track,
                        cols: cols,
                        selected: _selectedIds.contains(track.id),
                        onToggleSelect: () => _toggleSelection(track.id),
                        onTap: () => context
                            .read<PlaybackService>()
                            .playAll(visible, startIndex: index),
                        onChanged: _loadTracks,
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildGrid(List<Track> visible) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final crossAxisCount = (width / 330).floor().clamp(1, 5);
        return GridView.builder(
          controller: _scrollController,
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 72),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: crossAxisCount,
            mainAxisExtent: 74,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
          ),
          itemCount: visible.length,
          itemBuilder: (context, index) {
            final track = visible[index];
            return _TrackGridCard(
              track: track,
              selected: _selectedIds.contains(track.id),
              onToggleSelect: () => _toggleSelection(track.id),
              onTap: () => context
                  .read<PlaybackService>()
                  .playAll(visible, startIndex: index),
              onChanged: _loadTracks,
            );
          },
        );
      },
    );
  }
}

class _TableColumns {
  const _TableColumns({
    required this.cover,
    required this.title,
    required this.artists,
    required this.album,
    required this.genres,
    required this.year,
    required this.menu,
  });

  final double cover;
  final double title;
  final double artists;
  final double album;
  final double genres;
  final double year;
  final double menu;

  factory _TableColumns.forWidth(double totalWidth) {
    const cover = 52.0;
    const year = 96.0;
    const menu = 52.0;
    final flex = math.max(totalWidth - cover - year - menu, 600.0);
    final title = flex * 0.30;
    final artists = flex * 0.24;
    final album = flex * 0.26;
    final genres = flex - title - artists - album;
    return _TableColumns(
      cover: cover,
      title: title,
      artists: artists,
      album: album,
      genres: genres,
      year: year,
      menu: menu,
    );
  }
}

class _HeaderRow extends StatelessWidget {
  const _HeaderRow({required this.cols});

  final _TableColumns cols;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final border = theme.colorScheme.outlineVariant.withValues(alpha: 0.25);
    final style = theme.textTheme.labelSmall?.copyWith(
      fontWeight: FontWeight.w600,
      color: theme.colorScheme.onSurface.withValues(alpha: 0.65),
    );

    Widget cell(double width, Widget child, {bool rightBorder = true}) {
      return Container(
        width: width,
        height: 36,
        alignment: Alignment.centerLeft,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          border: rightBorder
              ? Border(right: BorderSide(color: border, width: 1))
              : null,
        ),
        child: child,
      );
    }

    return Container(
      height: 36,
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        border: Border(
          top: BorderSide(color: border, width: 1),
          bottom: BorderSide(color: border, width: 1),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: cols.cover,
            height: 36,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              border: Border(right: BorderSide(color: border, width: 1)),
            ),
            child: Icon(
              Icons.album,
              size: 18,
              color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
            ),
          ),
          cell(cols.title, Text('Title', style: style)),
          cell(cols.artists, Text('Artists', style: style)),
          cell(cols.album, Text('Album', style: style)),
          cell(cols.genres, Text('Genres', style: style)),
          cell(cols.year, Text('Year', style: style)),
          SizedBox(width: cols.menu),
        ],
      ),
    );
  }
}

class _TrackRow extends StatefulWidget {
  const _TrackRow({
    required this.track,
    required this.cols,
    required this.selected,
    required this.onToggleSelect,
    required this.onTap,
    required this.onChanged,
  });

  final Track track;
  final _TableColumns cols;
  final bool selected;
  final VoidCallback onToggleSelect;
  final VoidCallback onTap;
  final VoidCallback onChanged;

  @override
  State<_TrackRow> createState() => _TrackRowState();
}

class _TrackRowState extends State<_TrackRow> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final border = cs.outlineVariant.withValues(alpha: 0.22);
    final showCheckbox = _hovered || widget.selected;

    Widget cell(double width, Widget child) {
      return Container(
        width: width,
        height: 52,
        alignment: Alignment.centerLeft,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          border: Border(right: BorderSide(color: border, width: 1)),
        ),
        child: child,
      );
    }

    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: InkWell(
        onTap: widget.onTap,
        onSecondaryTapDown: (d) => showTrackContextMenu(
          context: context,
          track: widget.track,
          globalPosition: d.globalPosition,
          onDeleted: widget.onChanged,
          onRefreshed: widget.onChanged,
        ),
        onLongPress: () {
          final box = context.findRenderObject() as RenderBox?;
          final pos = box?.localToGlobal(Offset.zero) ?? Offset.zero;
          showTrackContextMenu(
            context: context,
            track: widget.track,
            globalPosition: pos,
            onDeleted: widget.onChanged,
            onRefreshed: widget.onChanged,
          );
        },
        child: Container(
          height: 52,
          decoration: BoxDecoration(
            color: widget.selected
                ? cs.primary.withValues(alpha: 0.08)
                : null,
            border: Border(bottom: BorderSide(color: border, width: 1)),
          ),
          child: Row(
            children: [
              Container(
                width: widget.cols.cover,
                height: 52,
                decoration: BoxDecoration(
                  border: Border(right: BorderSide(color: border, width: 1)),
                ),
                child: showCheckbox
                    ? Container(
                        color: cs.surfaceContainerHighest,
                        alignment: Alignment.center,
                        child: Checkbox(
                          value: widget.selected,
                          onChanged: (_) => widget.onToggleSelect(),
                        ),
                      )
                    : _buildTrackCover(widget.track, cs, cacheSize: 104),
              ),
              cell(
                widget.cols.title,
                Text(
                  widget.track.title,
                  style: theme.textTheme.bodyMedium,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              cell(
                widget.cols.artists,
                ArtistLinks(
                  artists: widget.track.artist,
                  style: theme.textTheme.bodySmall,
                ),
              ),
              cell(
                widget.cols.album,
                _HoverLinkText(
                  text: widget.track.album ?? 'Unknown Album',
                  enabled: !MetadataNavigation.isUnknown(widget.track.album),
                  style: theme.textTheme.bodySmall,
                  onTap: () => MetadataNavigation.openAlbumByName(
                    context,
                    widget.track.album,
                  ),
                ),
              ),
              cell(
                widget.cols.genres,
                _HoverLinkText(
                  text: widget.track.genre ?? 'Unknown Genre',
                  enabled: !MetadataNavigation.isUnknown(widget.track.genre),
                  style: theme.textTheme.bodySmall,
                  onTap: () => MetadataNavigation.openGenre(
                    context,
                    widget.track.genre!,
                  ),
                ),
              ),
              cell(
                widget.cols.year,
                Text(
                  widget.track.year?.toString() ?? '',
                  style: theme.textTheme.bodySmall,
                ),
              ),
              SizedBox(
                width: widget.cols.menu,
                height: 52,
                child: Builder(
                  builder: (btnCtx) => IconButton(
                    icon: const Icon(Icons.more_vert, size: 18),
                    tooltip: 'More options',
                    onPressed: () {
                      final box = btnCtx.findRenderObject() as RenderBox;
                      showTrackContextMenu(
                        context: context,
                        track: widget.track,
                        globalPosition: box.localToGlobal(Offset.zero),
                        onDeleted: widget.onChanged,
                        onRefreshed: widget.onChanged,
                      );
                    },
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TrackGridCard extends StatefulWidget {
  const _TrackGridCard({
    required this.track,
    required this.selected,
    required this.onToggleSelect,
    required this.onTap,
    required this.onChanged,
  });

  final Track track;
  final bool selected;
  final VoidCallback onToggleSelect;
  final VoidCallback onTap;
  final VoidCallback onChanged;

  @override
  State<_TrackGridCard> createState() => _TrackGridCardState();
}

class _TrackGridCardState extends State<_TrackGridCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final showCheckbox = _hovered || widget.selected;
    final albumPart = widget.track.album ?? 'Unknown Album';
    final subline = widget.track.year != null
        ? '$albumPart • ${widget.track.year}'
        : albumPart;

    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: Material(
        color: widget.selected
            ? cs.primary.withValues(alpha: 0.12)
            : cs.surfaceContainerLow,
        borderRadius: BorderRadius.circular(8),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: widget.onTap,
          onSecondaryTapDown: (d) => showTrackContextMenu(
            context: context,
            track: widget.track,
            globalPosition: d.globalPosition,
            onDeleted: widget.onChanged,
            onRefreshed: widget.onChanged,
          ),
          onLongPress: () {
            final box = context.findRenderObject() as RenderBox?;
            final pos = box?.localToGlobal(Offset.zero) ?? Offset.zero;
            showTrackContextMenu(
              context: context,
              track: widget.track,
              globalPosition: pos,
              onDeleted: widget.onChanged,
              onRefreshed: widget.onChanged,
            );
          },
          child: Row(
            children: [
              SizedBox(
                width: 74,
                height: 74,
                child: showCheckbox
                    ? Container(
                        color: cs.surfaceContainerHighest,
                        alignment: Alignment.center,
                        child: Checkbox(
                          value: widget.selected,
                          onChanged: (_) => widget.onToggleSelect(),
                        ),
                      )
                    : _buildTrackCover(widget.track, cs, cacheSize: 148),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.track.title,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        widget.track.artist,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: cs.onSurfaceVariant,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        subline,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: cs.onSurfaceVariant,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HoverLinkText extends StatefulWidget {
  const _HoverLinkText({
    required this.text,
    required this.enabled,
    required this.style,
    required this.onTap,
  });

  final String text;
  final bool enabled;
  final TextStyle? style;
  final VoidCallback onTap;

  @override
  State<_HoverLinkText> createState() => _HoverLinkTextState();
}

class _HoverLinkTextState extends State<_HoverLinkText> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled) {
      return Text(
        widget.text,
        style: widget.style,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      );
    }
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: Text(
          widget.text,
          style: widget.style?.copyWith(
            decoration: _hovered ? TextDecoration.underline : null,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
    );
  }
}

Widget _buildTrackCover(Track track, ColorScheme cs, {required int cacheSize}) {
  return CoverImage(
    coverPath: track.coverPath,
    cacheWidth: cacheSize,
    iconSize: 20,
  );
}
