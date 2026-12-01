// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Shashwat Kushwaha

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:provider/provider.dart';

import 'package:shash_music/core/constants.dart';
import 'package:shash_music/data/models/track.dart';
import 'package:shash_music/platform/platform_bridge.dart';
import 'package:shash_music/services/playback_service.dart';
import 'package:shash_music/services/scanner_service.dart';
import 'package:shash_music/services/settings_service.dart';
import 'package:shash_music/ui/library/library_toolbar.dart';

/// Folder browser for the FOLDERS tab (`08-folders.png`).
class FoldersView extends StatefulWidget {
  const FoldersView({super.key});

  @override
  State<FoldersView> createState() => _FoldersViewState();
}

class _FoldersViewState extends State<FoldersView> {
  String? _currentPath;
  bool _showHidden = false;

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsService>();
    final isGrid = settings.foldersGridView;
    final scanner = context.watch<ScannerService>();
    final roots = settings.libraryFolders;
    final colorScheme = Theme.of(context).colorScheme;

    if (roots.isEmpty) {
      return EmptyLibraryState(
        message: 'No music folders configured.',
        onAddFolder: () async {
          final folder = await PlatformBridge.instance.pickFolder();
          if (folder != null && context.mounted) {
            settings.addLibraryFolder(folder);
            await scanner.scan();
          }
        },
      );
    }

    final folders = <Directory>[];
    final files = <File>[];
    final exts = AppConstants.supportedAudioExtensions.map((e) => '.$e').toSet();

    if (_currentPath == null) {
      for (final r in roots) {
        final d = Directory(r);
        if (d.existsSync()) folders.add(d);
      }
    } else {
      final dir = Directory(_currentPath!);
      if (dir.existsSync()) {
        for (final entity in dir.listSync()) {
          final name = p.basename(entity.path);
          if (!_showHidden && name.startsWith('.')) continue;
          if (entity is Directory) {
            folders.add(entity);
          } else if (entity is File &&
              exts.contains(p.extension(entity.path).toLowerCase())) {
            files.add(entity);
          }
        }
        folders.sort((a, b) => a.path.toLowerCase().compareTo(b.path.toLowerCase()));
        files.sort((a, b) => a.path.toLowerCase().compareTo(b.path.toLowerCase()));
      }
    }

    return Stack(
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Navigation & toggles row
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.arrow_back, size: 20),
                    tooltip: 'Up',
                    onPressed: _currentPath == null
                        ? null
                        : () {
                            if (roots.contains(_currentPath)) {
                              setState(() => _currentPath = null);
                            } else {
                              setState(() => _currentPath = p.dirname(_currentPath!));
                            }
                          },
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _currentPath ?? 'Folders',
                      style: Theme.of(context).textTheme.titleSmall,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  IconButton(
                    icon: Icon(isGrid ? Icons.view_list : Icons.grid_view, size: 20),
                    tooltip: isGrid ? 'List view' : 'Grid view',
                    onPressed: () => settings.foldersGridView = !isGrid,
                  ),
                  IconButton(
                    icon: Icon(
                      _showHidden ? Icons.visibility : Icons.visibility_off,
                      size: 20,
                    ),
                    tooltip: _showHidden ? 'Hide hidden files' : 'Show hidden files',
                    onPressed: () => setState(() => _showHidden = !_showHidden),
                  ),
                ],
              ),
            ),
            Expanded(
              child: isGrid
                  ? GridView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 72),
                      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                        maxCrossAxisExtent: 260,
                        mainAxisSpacing: 12,
                        crossAxisSpacing: 12,
                        childAspectRatio: 2.5,
                      ),
                      itemCount: folders.length + files.length,
                      itemBuilder: (ctx, i) {
                        if (i < folders.length) {
                          final d = folders[i];
                          return Card(
                            color: colorScheme.surfaceContainer,
                            child: InkWell(
                              borderRadius: BorderRadius.circular(12),
                              onTap: () => setState(() => _currentPath = d.path),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 16),
                                child: Row(
                                  children: [
                                    const Icon(Icons.folder, size: 32),
                                    const SizedBox(width: 14),
                                    Expanded(
                                      child: Text(
                                        p.basename(d.path),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        }
                        final f = files[i - folders.length];
                        return Card(
                          color: colorScheme.surfaceContainerLow,
                          child: InkWell(
                            borderRadius: BorderRadius.circular(12),
                            onTap: () => _playFiles(files, i - folders.length),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 16),
                              child: Row(
                                children: [
                                  const Icon(Icons.audio_file_outlined, size: 28),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Text(
                                      p.basename(f.path),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.only(bottom: 72),
                      itemCount: folders.length + files.length,
                      itemExtent: 52,
                      itemBuilder: (ctx, i) {
                        if (i < folders.length) {
                          final d = folders[i];
                          return ListTile(
                            leading: const Icon(Icons.folder),
                            title: Text(p.basename(d.path)),
                            onTap: () => setState(() => _currentPath = d.path),
                          );
                        }
                        final f = files[i - folders.length];
                        return ListTile(
                          leading: const Icon(Icons.audio_file_outlined),
                          title: Text(p.basename(f.path)),
                          onTap: () => _playFiles(files, i - folders.length),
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
            heroTag: 'rescan_folders',
            tooltip: 'Rescan library',
            onPressed: scanner.isScanning ? null : scanner.scan,
            child: const Icon(Icons.refresh),
          ),
        ),
      ],
    );
  }

  Future<void> _playFiles(List<File> files, int startIndex) async {
    final scanner = context.read<ScannerService>();
    final tracks = <Track>[];
    for (final f in files) {
      final t = await scanner.readTrackMetadata(f.path);
      if (t != null) tracks.add(t);
    }
    if (tracks.isNotEmpty && mounted) {
      await context
          .read<PlaybackService>()
          .playAll(tracks, startIndex: startIndex);
    }
  }
}
