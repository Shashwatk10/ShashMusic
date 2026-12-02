// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Shashwat Kushwaha

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import 'package:shash_music/data/database.dart';
import 'package:shash_music/data/models/playlist.dart';
import 'package:shash_music/data/models/track.dart';
import 'package:shash_music/platform/platform_bridge.dart';
import 'package:shash_music/services/playback_service.dart';
import 'package:shash_music/services/scanner_service.dart';
import 'package:shash_music/ui/library/track_menu.dart';
import 'package:shash_music/ui/shell/bottom_play_bar.dart';

/// Playlists tab (`09-playlists.png`): built-in Liked songs & History,
/// custom playlists, M3U import/export, and floating create button.
class PlaylistsView extends StatefulWidget {
  const PlaylistsView({super.key});

  @override
  State<PlaylistsView> createState() => _PlaylistsViewState();
}

class _PlaylistsViewState extends State<PlaylistsView>
    with AutomaticKeepAliveClientMixin {
  List<Playlist> _playlists = [];

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    final list = context.read<AppDatabase>().getPlaylists();
    setState(() => _playlists = list);
  }

  Future<void> _createPlaylistDialog() async {
    final controller = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('New playlist'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(hintText: 'Playlist name'),
          onSubmitted: (v) => Navigator.of(ctx).pop(v.trim()),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: _importM3u,
            child: const Text('Import M3U'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(controller.text.trim()),
            child: const Text('Create'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (name != null && name.isNotEmpty && mounted) {
      context.read<AppDatabase>().createPlaylist(
            id: const Uuid().v4(),
            name: name,
          );
      _load();
    }
  }

  Future<void> _importM3u() async {
    Navigator.of(context).pop();
    final path = await PlatformBridge.instance.pickAudioFile();
    if (path == null || !mounted) return;
    final file = File(path);
    if (!file.existsSync()) return;

    final lines = await file.readAsLines();
    if (!mounted) return;
    final db = context.read<AppDatabase>();
    final scanner = context.read<ScannerService>();
    final id = const Uuid().v4();
    final name = file.uri.pathSegments.last.replaceAll(RegExp(r'\.m3u8?$', caseSensitive: false), '');
    db.createPlaylist(id: id, name: name);

    for (final line in lines) {
      final trimmed = line.trim();
      if (trimmed.isEmpty || trimmed.startsWith('#')) continue;
      final existing = db.getTrackByPath(trimmed);
      if (existing != null) {
        db.addTrackToPlaylist(id, existing.id);
      } else if (File(trimmed).existsSync()) {
        await scanner.refreshFile(trimmed);
        final added = db.getTrackByPath(trimmed);
        if (added != null) db.addTrackToPlaylist(id, added.id);
      }
    }
    if (mounted) _load();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final colorScheme = Theme.of(context).colorScheme;

    return Stack(
      children: [
        ListView.separated(
          padding: const EdgeInsets.only(bottom: 72),
          itemCount: _playlists.length,
          separatorBuilder: (_, _) => Divider(
            height: 1,
            color: colorScheme.outlineVariant.withValues(alpha: 0.25),
          ),
          itemBuilder: (ctx, i) {
            final pl = _playlists[i];
            final icon = switch (pl.id) {
              'liked' => Icons.music_note,
              'history' => Icons.history,
              _ => Icons.queue_music,
            };
            return ListTile(
              leading: CircleAvatar(
                backgroundColor: colorScheme.primary.withValues(alpha: 0.2),
                child: Icon(icon, color: colorScheme.primary),
              ),
              title: Text(pl.name),
              subtitle: Text('${pl.trackIds.length} Tracks'),
              trailing: pl.isBuiltIn
                  ? null
                  : IconButton(
                      icon: const Icon(Icons.delete_outline, size: 18),
                      tooltip: 'Delete playlist',
                      onPressed: () {
                        context.read<AppDatabase>().deletePlaylist(pl.id);
                        _load();
                      },
                    ),
              onTap: () async {
                await Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => _PlaylistDetailPage(playlist: pl),
                  ),
                );
                if (mounted) _load();
              },
            );
          },
        ),
        Positioned(
          bottom: 16,
          right: 16,
          child: FloatingActionButton(
            heroTag: 'create_playlist',
            tooltip: 'Create playlist',
            onPressed: _createPlaylistDialog,
            child: const Icon(Icons.edit),
          ),
        ),
      ],
    );
  }
}

class _PlaylistDetailPage extends StatefulWidget {
  const _PlaylistDetailPage({required this.playlist});

  final Playlist playlist;

  @override
  State<_PlaylistDetailPage> createState() => _PlaylistDetailPageState();
}

class _PlaylistDetailPageState extends State<_PlaylistDetailPage> {
  List<Track> _tracks = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    final db = context.read<AppDatabase>();
    final list = widget.playlist.id == 'history'
        ? db.getHistory(limit: 100)
        : db.getPlaylistTracks(widget.playlist.id);
    setState(() => _tracks = list);
  }

  Future<void> _exportM3u() async {
    final folder = await PlatformBridge.instance.pickFolder(title: 'Export M3U to folder');
    if (folder == null || !mounted) return;
    final out = File('$folder\\${widget.playlist.name}.m3u8');
    final buf = StringBuffer('#EXTM3U\n');
    for (final t in _tracks) {
      buf.writeln('#EXTINF:${t.duration.inSeconds},${t.artist} - ${t.title}');
      buf.writeln(t.filePath);
    }
    await out.writeAsString(buf.toString());
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Exported to ${out.path}')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.playlist.name),
        actions: [
          IconButton(
            icon: const Icon(Icons.play_arrow),
            tooltip: 'Play all',
            onPressed: _tracks.isEmpty
                ? null
                : () => context.read<PlaybackService>().playAll(_tracks),
          ),
          IconButton(
            icon: const Icon(Icons.file_upload_outlined),
            tooltip: 'Export M3U',
            onPressed: _tracks.isEmpty ? null : _exportM3u,
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: _tracks.isEmpty
                ? const Center(child: Text('No tracks in this playlist'))
                : ListView.builder(
                    itemCount: _tracks.length,
                    itemExtent: 52,
                    itemBuilder: (ctx, i) {
                      final t = _tracks[i];
                      return ListTile(
                        title: Text(t.title,
                            maxLines: 1, overflow: TextOverflow.ellipsis),
                        subtitle: Text(t.artist,
                            maxLines: 1, overflow: TextOverflow.ellipsis),
                        trailing: widget.playlist.id == 'history'
                            ? null
                            : IconButton(
                                icon: const Icon(Icons.remove, size: 18),
                                tooltip: 'Remove from playlist',
                                onPressed: () {
                                  context
                                      .read<AppDatabase>()
                                      .removeTrackFromPlaylist(
                                          widget.playlist.id, t.id);
                                  _load();
                                },
                              ),
                        onTap: () => context
                            .read<PlaybackService>()
                            .playAll(_tracks, startIndex: i),
                        onLongPress: () => showTrackContextMenu(
                          context: context,
                          track: t,
                          globalPosition: Offset.zero,
                          onDeleted: _load,
                          onRefreshed: _load,
                        ),
                      );
                    },
                  ),
          ),
          const SizedBox(height: 96, child: BottomPlayBar()),
        ],
      ),
    );
  }
}
