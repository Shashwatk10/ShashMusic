// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Shashwat Kushwaha

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_taglib/flutter_taglib.dart';
import 'package:provider/provider.dart';

import 'package:shash_music/data/models/track.dart';
import 'package:shash_music/services/app_logger.dart';
import 'package:shash_music/services/library_service.dart';
import 'package:shash_music/services/playback_service.dart';
import 'package:shash_music/services/scanner_service.dart';

/// Safe tag writer that uses copy-modify-swap so a crash or failure midway
/// can never corrupt the original audio file.
class SafeTagWriter {
  SafeTagWriter._();

  static Future<void> writeTags({
    required String filePath,
    required String title,
    required String artist,
    required String album,
    required String genre,
    int? year,
    int? trackNumber,
  }) async {
    final original = File(filePath);
    if (!original.existsSync()) {
      throw FileSystemException('File not found', filePath);
    }

    final tmpPath = '$filePath.shash_tmp';
    final bakPath = '$filePath.shash_bak';
    final tmpFile = File(tmpPath);
    final bakFile = File(bakPath);

    try {
      await original.copy(tmpPath);
      final tag = TagLibFile.open(tmpPath);
      if (tag == null) {
        throw StateError('TagLib failed to open temporary copy');
      }
      try {
        tag.title = title;
        tag.artist = artist;
        tag.album = album;
        tag.genre = genre;
        if (year != null) tag.year = year;
        if (trackNumber != null) tag.track = trackNumber;
        final saved = tag.save();
        if (!saved) {
          throw StateError('TagLib save() returned false: ${TagLibFile.lastError}');
        }
      } finally {
        tag.close();
      }

      if (!tmpFile.existsSync() || tmpFile.lengthSync() == 0) {
        throw StateError('Temporary file missing or empty after tag write');
      }

      // Atomic backup + swap
      await original.rename(bakPath);
      try {
        await tmpFile.rename(filePath);
        if (bakFile.existsSync()) await bakFile.delete();
      } catch (e) {
        if (bakFile.existsSync() && !original.existsSync()) {
          await bakFile.rename(filePath);
        }
        rethrow;
      }
    } catch (e, st) {
      AppLogger.log('Tag write failed for $filePath', e, st);
      if (tmpFile.existsSync()) {
        try {
          await tmpFile.delete();
        } catch (_) {}
      }
      rethrow;
    }
  }
}

/// Dialog for editing a track's tags safely.
class TagEditorDialog extends StatefulWidget {
  const TagEditorDialog({super.key, required this.track});

  final Track track;

  static Future<bool?> show(BuildContext context, {required Track track}) {
    return showDialog<bool>(
      context: context,
      builder: (_) => TagEditorDialog(track: track),
    );
  }

  @override
  State<TagEditorDialog> createState() => _TagEditorDialogState();
}

class _TagEditorDialogState extends State<TagEditorDialog> {
  late final TextEditingController _title;
  late final TextEditingController _artist;
  late final TextEditingController _album;
  late final TextEditingController _genre;
  late final TextEditingController _year;
  late final TextEditingController _trackNum;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _title = TextEditingController(text: widget.track.title);
    _artist = TextEditingController(text: widget.track.artist);
    _album = TextEditingController(text: widget.track.album ?? '');
    _genre = TextEditingController(text: widget.track.genre ?? '');
    _year = TextEditingController(text: widget.track.year?.toString() ?? '');
    _trackNum =
        TextEditingController(text: widget.track.trackNumber?.toString() ?? '');
  }

  @override
  void dispose() {
    _title.dispose();
    _artist.dispose();
    _album.dispose();
    _genre.dispose();
    _year.dispose();
    _trackNum.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _error = null;
    });
    final playback = context.read<PlaybackService>();
    final scanner = context.read<ScannerService>();
    final isCurrentlyPlayingFile =
        playback.currentTrack?.filePath == widget.track.filePath;
    final wasPlaying = isCurrentlyPlayingFile && playback.isPlaying;
    final savedPos = isCurrentlyPlayingFile ? playback.position : Duration.zero;

    try {
      if (isCurrentlyPlayingFile) {
        await playback.releaseFileHandle();
      }
      await SafeTagWriter.writeTags(
        filePath: widget.track.filePath,
        title: _title.text.trim(),
        artist: _artist.text.trim(),
        album: _album.text.trim(),
        genre: _genre.text.trim(),
        year: int.tryParse(_year.text.trim()),
        trackNumber: int.tryParse(_trackNum.text.trim()),
      );
      await scanner.refreshFile(widget.track.filePath);
      if (isCurrentlyPlayingFile) {
        await playback.reopenCurrentAt(savedPos, play: wasPlaying);
      }
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (isCurrentlyPlayingFile) {
        await playback.reopenCurrentAt(savedPos, play: wasPlaying);
      }
      if (mounted) {
        setState(() {
          _saving = false;
          _error = '$e';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Edit tags'),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: _title,
                decoration: const InputDecoration(labelText: 'Title'),
              ),
              TextField(
                controller: _artist,
                decoration: const InputDecoration(labelText: 'Artist'),
              ),
              TextField(
                controller: _album,
                decoration: const InputDecoration(labelText: 'Album'),
              ),
              TextField(
                controller: _genre,
                decoration: const InputDecoration(labelText: 'Genre'),
              ),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _year,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Year'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      controller: _trackNum,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Track #'),
                    ),
                  ),
                ],
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(
                  _error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: _saving
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Save'),
        ),
      ],
    );
  }
}

/// Searchable track picker shown when the Tag Editor icon is clicked with no
/// active track loaded.
class TrackPickerForTagEditorDialog extends StatefulWidget {
  const TrackPickerForTagEditorDialog({super.key});

  static Future<void> show(BuildContext context) {
    return showDialog<void>(
      context: context,
      builder: (_) => const TrackPickerForTagEditorDialog(),
    );
  }

  @override
  State<TrackPickerForTagEditorDialog> createState() =>
      _TrackPickerForTagEditorDialogState();
}

class _TrackPickerForTagEditorDialogState
    extends State<TrackPickerForTagEditorDialog> {
  List<Track> _all = [];
  List<Track> _filtered = [];
  bool _loading = true;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final tracks = await context.read<LibraryService>().getTracks();
    if (!mounted) return;
    setState(() {
      _all = tracks;
      _filtered = tracks;
      _loading = false;
    });
  }

  void _filter(String q) {
    final lower = q.trim().toLowerCase();
    setState(() {
      _query = q;
      _filtered = lower.isEmpty
          ? _all
          : _all
              .where((t) =>
                  t.title.toLowerCase().contains(lower) ||
                  t.artist.toLowerCase().contains(lower) ||
                  (t.album ?? '').toLowerCase().contains(lower))
              .toList();
    });
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Select track to edit tags'),
      content: SizedBox(
        width: 460,
        height: 440,
        child: Column(
          children: [
            TextField(
              autofocus: true,
              decoration: const InputDecoration(
                hintText: 'Search tracks…',
                prefixIcon: Icon(Icons.search, size: 18),
                isDense: true,
                border: OutlineInputBorder(),
              ),
              onChanged: _filter,
            ),
            const SizedBox(height: 10),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _filtered.isEmpty
                      ? Center(
                          child: Text(
                            _query.isEmpty
                                ? 'No tracks in library.'
                                : 'No matching tracks.',
                          ),
                        )
                      : ListView.builder(
                          itemCount: _filtered.length,
                          itemExtent: 56,
                          itemBuilder: (ctx, i) {
                            final t = _filtered[i];
                            return ListTile(
                              title: Text(
                                t.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              subtitle: Text(
                                '${t.artist}${t.album != null ? ' • ${t.album}' : ''}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              onTap: () {
                                Navigator.of(ctx).pop();
                                TagEditorDialog.show(context, track: t);
                              },
                            );
                          },
                        ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Close'),
        ),
      ],
    );
  }
}
