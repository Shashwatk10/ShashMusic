// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Shashwat Kushwaha

import 'package:flutter/material.dart';

/// Shared library toolbar with Play all, Shuffle, Sort by, and Order controls.
class LibraryToolbar extends StatelessWidget {
  const LibraryToolbar({
    super.key,
    required this.sortOptions,
    required this.selectedSort,
    required this.ascending,
    required this.onPlayAll,
    required this.onShuffle,
    required this.onSortChanged,
    required this.onOrderChanged,
    this.leadingSortWidget,
  });

  final List<String> sortOptions;
  final String selectedSort;
  final bool ascending;
  final VoidCallback onPlayAll;
  final VoidCallback onShuffle;
  final ValueChanged<String> onSortChanged;
  final ValueChanged<bool> onOrderChanged;
  final Widget? leadingSortWidget;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: LayoutBuilder(
        builder: (context, constraints) => SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: ConstrainedBox(
            constraints: BoxConstraints(minWidth: constraints.maxWidth),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    FilledButton.icon(
                      icon: const Icon(Icons.play_arrow, size: 18),
                      label: const Text('Play all'),
                      onPressed: onPlayAll,
                    ),
                    const SizedBox(width: 8),
                    FilledButton.tonalIcon(
                      icon: const Icon(Icons.shuffle, size: 18),
                      label: const Text('Shuffle'),
                      onPressed: onShuffle,
                    ),
                  ],
                ),
                const SizedBox(width: 16),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (leadingSortWidget != null) ...[
                      leadingSortWidget!,
                      const SizedBox(width: 8),
                    ],
                    Text('Sort by: ',
                        style: Theme.of(context).textTheme.bodySmall),
                    DropdownButton<String>(
                      value: selectedSort,
                      isDense: true,
                      underline: const SizedBox.shrink(),
                      style: Theme.of(context).textTheme.bodySmall,
                      items: sortOptions
                          .map((e) => DropdownMenuItem(value: e, child: Text(e)))
                          .toList(),
                      onChanged: (v) {
                        if (v != null) onSortChanged(v);
                      },
                    ),
                    const SizedBox(width: 12),
                    Text('Order: ',
                        style: Theme.of(context).textTheme.bodySmall),
                    DropdownButton<bool>(
                      value: ascending,
                      isDense: true,
                      underline: const SizedBox.shrink(),
                      style: Theme.of(context).textTheme.bodySmall,
                      items: const [
                        DropdownMenuItem(value: true, child: Text('Ascending')),
                        DropdownMenuItem(
                            value: false, child: Text('Descending')),
                      ],
                      onChanged: (v) {
                        if (v != null) onOrderChanged(v);
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Shared empty-library state with an Add Music Folder action.
class EmptyLibraryState extends StatelessWidget {
  const EmptyLibraryState({
    super.key,
    required this.message,
    required this.onAddFolder,
  });

  final String message;
  final VoidCallback onAddFolder;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.library_music_outlined,
            size: 56,
            color: colorScheme.onSurface.withValues(alpha: 0.25),
          ),
          const SizedBox(height: 12),
          Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: colorScheme.onSurface.withValues(alpha: 0.6),
              fontSize: 14,
            ),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            icon: const Icon(Icons.create_new_folder_outlined, size: 18),
            label: const Text('Add Music Folder'),
            onPressed: onAddFolder,
          ),
        ],
      ),
    );
  }
}
