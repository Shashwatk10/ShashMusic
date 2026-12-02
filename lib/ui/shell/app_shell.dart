// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Shashwat Kushwaha

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:window_manager/window_manager.dart';
import 'package:shash_music/platform/platform_bridge.dart';
import 'package:shash_music/services/playback_service.dart';
import 'package:shash_music/services/settings_service.dart';
import 'package:shash_music/ui/now_playing/now_playing_screen.dart';
import 'package:shash_music/ui/shell/title_bar.dart';
import 'package:shash_music/ui/shell/bottom_play_bar.dart';
import 'package:shash_music/ui/library/albums_view.dart';
import 'package:shash_music/ui/library/tracks_view.dart';
import 'package:shash_music/ui/library/artists_view.dart';
import 'package:shash_music/ui/library/folders_view.dart';
import 'package:shash_music/ui/library/playlists_view.dart';
import 'package:shash_music/ui/library/search_results_view.dart';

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
  int _currentTabIndex = 1; // Open on TRACKS tab by default.
  String _debouncedSearch = '';
  Timer? _searchDebounce;
  final List<bool> _tabScrolled = List<bool>.filled(5, false);

  @override
  void initState() {
    super.initState();
    windowManager.addListener(this);
    HardwareKeyboard.instance.addHandler(_handleGlobalKey);
    WidgetsBinding.instance.addPostFrameCallback((_) => _checkFirstLaunch());
  }

  bool _handleGlobalKey(KeyEvent event) {
    if (event is! KeyDownEvent) return false;
    if (event.logicalKey != LogicalKeyboardKey.space) return false;
    final focusCtx = FocusManager.instance.primaryFocus?.context;
    if (focusCtx != null) {
      if (focusCtx.widget is EditableText ||
          focusCtx.findAncestorWidgetOfExactType<EditableText>() != null) {
        return false;
      }
    }
    if (!mounted) return false;
    context.read<PlaybackService>().togglePlayPause();
    return true;
  }

  Future<void> _checkFirstLaunch() async {
    final settings = context.read<SettingsService>();
    if (!settings.isFirstLaunch || !mounted) return;
    await settings.markFirstLaunchDone();
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    HardwareKeyboard.instance.removeHandler(_handleGlobalKey);
    windowManager.removeListener(this);
    super.dispose();
  }

  @override
  void onWindowMaximize() {
    if (NowPlayingScreen.isFullscreenNotifier.value) return;
    final s = context.read<SettingsService>();
    s.hasWindowState = true;
    s.windowMaximized = true;
  }

  @override
  void onWindowUnmaximize() async {
    if (NowPlayingScreen.isFullscreenNotifier.value) return;
    final s = context.read<SettingsService>();
    s.hasWindowState = true;
    s.windowMaximized = false;
    final b = await windowManager.getBounds();
    s.windowX = b.left;
    s.windowY = b.top;
    s.windowWidth = b.width;
    s.windowHeight = b.height;
  }

  @override
  void onWindowMoved() async {
    if (NowPlayingScreen.isFullscreenNotifier.value) return;
    if (await windowManager.isMaximized()) return;
    if (!mounted) return;
    final s = context.read<SettingsService>();
    final b = await windowManager.getBounds();
    s.hasWindowState = true;
    s.windowMaximized = false;
    s.windowX = b.left;
    s.windowY = b.top;
  }

  @override
  void onWindowResized() async {
    if (NowPlayingScreen.isFullscreenNotifier.value) return;
    if (await windowManager.isMaximized()) return;
    if (!mounted) return;
    final s = context.read<SettingsService>();
    final b = await windowManager.getBounds();
    s.hasWindowState = true;
    s.windowMaximized = false;
    s.windowWidth = b.width;
    s.windowHeight = b.height;
  }

  @override
  void onWindowClose() async {
    if (NowPlayingScreen.isFullscreenNotifier.value) {
      NowPlayingScreen.isFullscreenNotifier.value = false;
      await PlatformBridge.instance.setBorderlessFullscreen(false);
    }
    final playback = context.read<PlaybackService>();
    playback.saveState();
    await playback.pause();
    await windowManager.setProgressBar(-1).catchError((_) {});
    await windowManager.destroy();
  }

  Widget _wrapScrollTab(int index, Widget child) {
    return NotificationListener<ScrollNotification>(
      onNotification: (n) {
        if (n.metrics.axis == Axis.vertical &&
            (n is ScrollUpdateNotification ||
                n is ScrollEndNotification ||
                n is OverscrollNotification)) {
          final scrolled = n.metrics.pixels > 4.0;
          if (scrolled != _tabScrolled[index]) {
            setState(() => _tabScrolled[index] = scrolled);
          }
        }
        return false;
      },
      child: RepaintBoundary(child: child),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(
        children: [
          TitleBar(
            currentTabIndex: _currentTabIndex,
            tabs: kLibraryTabs,
            isScrolled: _tabScrolled[_currentTabIndex],
            onTabChanged: (index) {
              setState(() {
                _currentTabIndex = index;
                _debouncedSearch = '';
              });
            },
            onSearchChanged: (q) {
              _searchDebounce?.cancel();
              if (q.trim().isEmpty) {
                if (_debouncedSearch.isNotEmpty) {
                  setState(() => _debouncedSearch = '');
                }
                return;
              }
              _searchDebounce = Timer(const Duration(milliseconds: 150), () {
                if (mounted) setState(() => _debouncedSearch = q);
              });
            },
          ),
          Expanded(
            child: Stack(
              children: [
                IndexedStack(
                  index: _currentTabIndex,
                  children: [
                    _wrapScrollTab(0, const AlbumsView()),
                    _wrapScrollTab(1, const TracksView()),
                    _wrapScrollTab(2, const ArtistsView()),
                    _wrapScrollTab(3, const FoldersView()),
                    _wrapScrollTab(4, const PlaylistsView()),
                  ],
                ),
                if (_debouncedSearch.trim().isNotEmpty)
                  Positioned.fill(
                    child: Material(
                      color: Theme.of(context).colorScheme.surface,
                      child: SearchResultsView(query: _debouncedSearch),
                    ),
                  ),
              ],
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
