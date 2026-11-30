// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Shashwat Kushwaha

import 'package:flutter/material.dart';
import 'package:window_manager/window_manager.dart';
import 'package:shash_music/ui/shell/title_bar.dart';
import 'package:shash_music/ui/shell/bottom_play_bar.dart';
import 'package:shash_music/ui/library/albums_view.dart';
import 'package:shash_music/ui/library/tracks_view.dart';
import 'package:shash_music/ui/library/artists_view.dart';
import 'package:shash_music/ui/library/folders_view.dart';
import 'package:shash_music/ui/library/playlists_view.dart';

/// The tabs shown in the title bar.
const List<String> kLibraryTabs = [
  'ALBUMS',
  'TRACKS',
  'ARTISTS',
  'FOLDERS',
  'PLAYLISTS',
];

/// Root scaffold of the application.
///
/// Hosts the custom title bar, the current library tab body, and the bottom
/// playback bar. Uses [WindowListener] to handle close-to-quit behavior.
class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> with WindowListener {
  int _currentTabIndex = 0;
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    windowManager.addListener(this);
  }

  @override
  void dispose() {
    windowManager.removeListener(this);
    super.dispose();
  }

  @override
  void onWindowClose() async {
    await windowManager.destroy();
  }

  Widget _buildBody() {
    switch (_currentTabIndex) {
      case 0:
        return AlbumsView(searchQuery: _searchQuery);
      case 1:
        return TracksView(searchQuery: _searchQuery);
      case 2:
        return ArtistsView(searchQuery: _searchQuery);
      case 3:
        return const FoldersView();
      case 4:
        return const PlaylistsView();
      default:
        return AlbumsView(searchQuery: _searchQuery);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(
        children: [
          TitleBar(
            currentTabIndex: _currentTabIndex,
            tabs: kLibraryTabs,
            onTabChanged: (index) {
              setState(() => _currentTabIndex = index);
            },
            onSearchChanged: (q) {
              setState(() => _searchQuery = q);
            },
          ),
          Expanded(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 180),
              child: _buildBody(),
            ),
          ),
          const SizedBox(
            height: 96,
            child: BottomPlayBar(),
          ),
        ],
      ),
    );
  }
}
