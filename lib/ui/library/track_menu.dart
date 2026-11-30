// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Shashwat Kushwaha

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:shash_music/data/database.dart';
import 'package:shash_music/data/models/track.dart';
import 'package:shash_music/platform/platform_bridge.dart';
import 'package:shash_music/services/library_service.dart';
import 'package:shash_music/services/queue_service.dart';
import 'package:shash_music/services/scanner_service.dart';
import 'package:shash_music/ui/library/album_page.dart';
import 'package:shash_music/ui/library/artist_genre_page.dart';
import 'package:shash_music/ui/widgets/tag_editor_dialog.dart';

/// Shared navigation & metadata link helpers (section 5A).
class MetadataNavigation {
  MetadataNavigation._();

  static bool isUnknown(String? value) {
    if (value == null) return true;
    final lower = value.trim().toLowerCase();
    return lower.isEmpty || lower == 'unknown' || lower == 'unknown artist' || lower == 'unknown album';
  }

  static Future<void> openAlbumByName(BuildContext context, String? albumTitle) async {
    if (isUnknown(albumTitle)) return;
    final album = await context.read<LibraryService>().getAlbumByTitle(albumTitle!.trim());
    if (album != null && context.mounted) {
      Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => AlbumPage(album: album)),
      );
    }
  }

  static Future<void> openArtistByName(BuildContext context, String artistName) async {
    if (isUnknown(artistName)) return;
    final trimmed = artistName.trim();
    final artist = await context.read<LibraryService>().getArtistByName(trimmed);
    if (!context.mounted) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ArtistGenrePage.artist(
          artistName: artist?.name ?? trimmed,
          artistId: artist?.id,
          imagePath: artist?.imagePath,
        ),
      ),
    );
  }

  static void openGenre(BuildContext context, String genre) {
    if (isUnknown(genre)) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ArtistGenrePage.genre(genre: genre.trim()),
      ),
    );
  }
}

/// Renders comma/semicolon-separated artists as individually clickable links.
class ArtistLinks extends StatelessWidget {
  const ArtistLinks({
    super.key,
    required this.artists,
    this.style,
  });

  final String artists;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final parts = artists
        .split(RegExp(r'\s*[,;/]\s*'))
        .where((s) => s.trim().isNotEmpty)
        .toList();
    if (parts.isEmpty) {
      return Text(artists, style: style, maxLines: 1, overflow: TextOverflow.ellipsis);
    }

    return Wrap(
      spacing: 4,
      runSpacing: 2,
      children: [
        for (var i = 0; i < parts.length; i++) ...[
          _MetadataLink(
            text: i < parts.length - 1 ? '${parts[i]},' : parts[i],
            style: style,
            enabled: !MetadataNavigation.isUnknown(parts[i]),
            onTap: () => MetadataNavigation.openArtistByName(context, parts[i]),
          ),
        ],
      ],
    );
  }
}

class _MetadataLink extends StatefulWidget {
  const _MetadataLink({
    required this.text,
    required this.enabled,
    required this.onTap,
    this.style,
  });

  final String text;
  final bool enabled;
  final VoidCallback onTap;
  final TextStyle? style;

  @override
  State<_MetadataLink> createState() => _MetadataLinkState();
}

class _MetadataLinkState extends State<_MetadataLink> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled) {
      return Text(widget.text, style: widget.style, maxLines: 1, overflow: TextOverflow.ellipsis);
    }
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: Text(
          widget.text,
          style: (widget.style ?? const TextStyle()).copyWith(
            decoration: _hovered ? TextDecoration.underline : TextDecoration.none,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
    );
  }
}

/// Shows the standard Track context menu in the required order (section 5).
Future<void> showTrackContextMenu({
  required BuildContext context,
  required Track track,
  required Offset globalPosition,
  VoidCallback? onDeleted,
  VoidCallback? onRefreshed,
}) async {
  final overlay = Overlay.of(context).context.findRenderObject() as RenderBox;
  final position = RelativeRect.fromRect(
    Rect.fromLTWH(globalPosition.dx, globalPosition.dy, 1, 1),
    Offset.zero & overlay.size,
  );

  final selected = await showMenu<String>(
    context: context,
    position: position,
    items: const [
      PopupMenuItem(value: 'play_next', child: Text('Play next')),
      PopupMenuItem(value: 'add_queue', child: Text('Add to now playing')),
      PopupMenuItem(value: 'add_playlist', child: Text('Add to playlist')),
      PopupMenuItem(value: 'show_album', child: Text('Show album')),
      PopupMenuItem(value: 'show_artist', child: Text('Show artist')),
      PopupMenuItem(value: 'show_folder', child: Text('Show in file manager')),
      PopupMenuItem(value: 'file_info', child: Text('File information')),
      PopupMenuItem(value: 'edit_tags', child: Text('Edit tags')),
      PopupMenuItem(value: 'refresh', child: Text('Refresh')),
      PopupMenuItem(value: 'delete', child: Text('Delete')),
    ],
  );

  if (selected == null || !context.mounted) return;
  final queue = context.read<QueueService>();

  switch (selected) {
    case 'play_next':
      queue.addNext(track);
    case 'add_queue':
      queue.addToQueue(track);
    case 'add_playlist':
      if (track.id > 0) {
        await PlaylistPickerDialog.show(context, trackId: track.id);
      }
    case 'show_album':
      await MetadataNavigation.openAlbumByName(context, track.album);
    case 'show_artist':
      await MetadataNavigation.openArtistByName(context, track.artist);
    case 'show_folder':
      await PlatformBridge.instance.showInFileManager(track.filePath);
    case 'file_info':
      await _showFileInfoDialog(context, track);
    case 'edit_tags':
      final updated = await TagEditorDialog.show(context, track: track);
      if (updated == true) onRefreshed?.call();
    case 'refresh':
      await context.read<ScannerService>().refreshFile(track.filePath);
      onRefreshed?.call();
    case 'delete':
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Move to Recycle Bin?'),
          content: Text('Delete "${track.title}"?\n${track.filePath}'),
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
      if (confirmed == true && context.mounted) {
        final ok = await PlatformBridge.instance.moveToTrash(track.filePath);
        if (ok && context.mounted) {
          context.read<AppDatabase>().deleteTrackByPath(track.filePath);
          onDeleted?.call();
        }
      }
  }
}

Future<void> _showFileInfoDialog(BuildContext context, Track track) {
  final sizeMb = (track.fileSize / (1024 * 1024)).toStringAsFixed(2);
  return showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('File information'),
      content: SelectableText(
        'Title: ${track.title}\n'
        'Artist: ${track.artist}\n'
        'Album: ${track.album ?? "Unknown"}\n'
        'Genre: ${track.genre ?? "Unknown"}\n'
        'Year: ${track.year ?? "Unknown"}\n'
        'Codec: ${track.codec ?? "Unknown"}\n'
        'Bitrate: ${track.bitrate ?? 0} kb/s\n'
        'Sample rate: ${track.sampleRate ?? 0} Hz\n'
        'Channels: ${track.channels ?? 0}\n'
        'Size: $sizeMb MB\n'
        'Path: ${track.filePath}',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(),
          child: const Text('Close'),
        ),
      ],
    ),
  );
}

/// Dialog to add a track to any playlist (including Liked songs).
class PlaylistPickerDialog extends StatelessWidget {
  const PlaylistPickerDialog({super.key, required this.trackId});

  final int trackId;

  static Future<void> show(BuildContext context, {required int trackId}) {
    return showDialog<void>(
      context: context,
      builder: (_) => PlaylistPickerDialog(trackId: trackId),
    );
  }

  @override
  Widget build(BuildContext context) {
    final db = context.read<AppDatabase>();
    final playlists = db.getPlaylists().where((p) => p.id != 'history').toList();

    return AlertDialog(
      title: const Text('Add to playlist'),
      content: SizedBox(
        width: 320,
        child: ListView.builder(
          shrinkWrap: true,
          itemCount: playlists.length,
          itemBuilder: (ctx, i) {
            final pl = playlists[i];
            return ListTile(
              leading: Icon(pl.id == 'liked' ? Icons.favorite : Icons.queue_music),
              title: Text(pl.name),
              subtitle: Text('${pl.trackIds.length} tracks'),
              onTap: () {
                db.addTrackToPlaylist(pl.id, trackId);
                Navigator.of(ctx).pop();
              },
            );
          },
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
      ],
    );
  }
}
