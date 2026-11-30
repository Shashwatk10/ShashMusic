// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Shashwat Kushwaha

import 'package:flutter/material.dart';
import 'package:window_manager/window_manager.dart';
import 'package:shash_music/ui/shell/title_bar.dart';
import 'package:shash_music/ui/shell/bottom_play_bar.dart';
import 'package:shash_music/ui/library/albums_view.dart';
import 'package:shash_music/ui/library/tracks_view.dart';
import 'package:shash_music/ui/library/placeholder_view.dart';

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

  // ---------------------------------------------------------------------------
  // WindowListener — close always quits, no tray / hide behavior.
  // ---------------------------------------------------------------------------

  @override
  void onWindowClose() async {
    await windowManager.destroy();
  }

  // ---------------------------------------------------------------------------
  // Tab body
  // ---------------------------------------------------------------------------

  Widget _buildBody() {
    switch (_currentTabIndex) {
      case 0:
        return const AlbumsView();
      case 1:
        return const TracksView();
      case 2:
      case 3:
      case 4:
        return const PlaceholderView();
      default:
        return const AlbumsView();
    }
  }

  // ---------------------------------------------------------------------------
  // Build
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(
        children: [
          // Custom title bar with tabs.
          TitleBar(
            currentTabIndex: _currentTabIndex,
            tabs: kLibraryTabs,
            onTabChanged: (index) {
              setState(() => _currentTabIndex = index);
            },
          ),

          // Main content area.
          Expanded(child: _buildBody()),

          // Bottom playback bar — fixed 96 px.
          const SizedBox(
            height: 96,
            child: BottomPlayBar(),
          ),
        ],
      ),
    );
  }
}
