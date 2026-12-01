// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Shashwat Kushwaha

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:window_manager/window_manager.dart';
import 'package:shash_music/core/constants.dart';
import 'package:shash_music/services/playback_service.dart';
import 'package:shash_music/ui/settings/settings_screen.dart';
import 'package:shash_music/ui/widgets/miniplayer_dialog.dart';
import 'package:shash_music/ui/widgets/tag_editor_dialog.dart';

/// Custom title bar with draggable area, library tabs, search, and
/// window control buttons (minimize / maximize-restore / close).
class TitleBar extends StatefulWidget {
  const TitleBar({
    super.key,
    required this.currentTabIndex,
    required this.tabs,
    required this.onTabChanged,
    this.onSearchChanged,
    this.isScrolled = false,
  });

  final int currentTabIndex;
  final List<String> tabs;
  final ValueChanged<int> onTabChanged;
  final ValueChanged<String>? onSearchChanged;
  final bool isScrolled;

  @override
  State<TitleBar> createState() => _TitleBarState();
}

class _TitleBarState extends State<TitleBar> {
  bool _isMaximized = false;
  bool _closeHovered = false;
  bool _searchExpanded = false;
  final TextEditingController _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _checkMaximized();
  }

  Future<void> _checkMaximized() async {
    _isMaximized = await windowManager.isMaximized();
    if (mounted) setState(() {});
  }

  // ---------------------------------------------------------------------------
  // Window actions
  // ---------------------------------------------------------------------------

  Future<void> _onMinimize() async => windowManager.minimize();

  Future<void> _onMaximizeRestore() async {
    if (await windowManager.isMaximized()) {
      await windowManager.unmaximize();
    } else {
      await windowManager.maximize();
    }
    _isMaximized = await windowManager.isMaximized();
    if (mounted) setState(() {});
  }

  Future<void> _onClose() async => windowManager.close();

  // ---------------------------------------------------------------------------
  // Build
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Slim title bar row: empty draggable area + window buttons only.
        Container(
          height: 30,
          color: colorScheme.surface,
          child: Row(
            children: [
              const SizedBox(width: 12),
              Text(
                AppConstants.appName,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: colorScheme.onSurface.withValues(alpha: 0.72),
                ),
              ),
              Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onPanStart: (_) => windowManager.startDragging(),
                  onDoubleTap: _onMaximizeRestore,
                  child: const SizedBox.expand(),
                ),
              ),
              _WindowButton(
                icon: Icons.remove,
                tooltip: 'Minimize',
                onPressed: _onMinimize,
              ),
              _WindowButton(
                icon: _isMaximized ? Icons.filter_none : Icons.crop_square,
                tooltip: _isMaximized ? 'Restore' : 'Maximize',
                onPressed: _onMaximizeRestore,
              ),
              MouseRegion(
                onEnter: (_) => setState(() => _closeHovered = true),
                onExit: (_) => setState(() => _closeHovered = false),
                child: _WindowButton(
                  icon: Icons.close,
                  tooltip: 'Close',
                  onPressed: _onClose,
                  backgroundColor: _closeHovered ? Colors.red : null,
                  iconColor: _closeHovered ? Colors.white : null,
                ),
              ),
            ],
          ),
        ),

        // Navigation & search header row.
        AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          height: 56,
          decoration: BoxDecoration(
            color: widget.isScrolled
                ? Color.alphaBlend(
                    colorScheme.primary.withValues(alpha: 0.06),
                    colorScheme.surfaceContainerHigh,
                  )
                : colorScheme.surface,
            border: widget.isScrolled
                ? Border(
                    bottom: BorderSide(
                      color: colorScheme.outlineVariant.withValues(alpha: 0.28),
                    ),
                  )
                : null,
          ),
          child: Row(
            children: [
              const SizedBox(width: 14),
              Image.asset(
                'assets/branding/logo.png',
                width: 24,
                height: 24,
                filterQuality: FilterQuality.medium,
                errorBuilder: (_, _, _) => Icon(
                  Icons.music_note,
                  size: 24,
                  color: colorScheme.primary,
                ),
              ),
              const SizedBox(width: 14),

              // Library tabs — never clipped; search shrinks/collapses first.
              Row(
                mainAxisSize: MainAxisSize.min,
                children: List.generate(widget.tabs.length, (i) {
                  final isActive = i == widget.currentTabIndex;
                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    child: _TabButton(
                      label: widget.tabs[i],
                      isActive: isActive,
                      onTap: () => widget.onTabChanged(i),
                    ),
                  );
                }),
              ),

              const SizedBox(width: 12),

              // Search box: shrinks first, collapses to an icon when narrow.
              Expanded(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final avail = constraints.maxWidth;
                    if (avail < 140 && !_searchExpanded) {
                      return Align(
                        alignment: Alignment.centerRight,
                        child: _TitleBarIconButton(
                          tooltip: 'Search',
                          onPressed: () =>
                              setState(() => _searchExpanded = true),
                          child: Icon(
                            Icons.search,
                            size: 18,
                            color: colorScheme.onSurface.withValues(alpha: 0.85),
                          ),
                        ),
                      );
                    }
                    final targetW = avail.clamp(80.0, 280.0);
                    return Align(
                      alignment: Alignment.centerRight,
                      child: SizedBox(
                        width: targetW,
                        height: 40,
                        child: TextField(
                          controller: _searchController,
                          autofocus: _searchExpanded && avail < 140,
                          onChanged: widget.onSearchChanged,
                          style: theme.textTheme.bodyMedium,
                          decoration: InputDecoration(
                            hintText: 'Search your music…',
                            hintStyle: theme.textTheme.bodySmall?.copyWith(
                              color:
                                  colorScheme.onSurface.withValues(alpha: 0.5),
                            ),
                            prefixIcon: Icon(Icons.search,
                                size: 18,
                                color: colorScheme.onSurface
                                    .withValues(alpha: 0.5)),
                            prefixIconConstraints:
                                const BoxConstraints(minWidth: 34),
                            suffixIcon: _searchExpanded
                                ? IconButton(
                                    icon: const Icon(Icons.close, size: 16),
                                    padding: EdgeInsets.zero,
                                    onPressed: () {
                                      _searchController.clear();
                                      widget.onSearchChanged?.call('');
                                      setState(() => _searchExpanded = false);
                                    },
                                  )
                                : null,
                            filled: true,
                            fillColor: colorScheme.surfaceContainerHighest
                                .withValues(alpha: 0.5),
                            contentPadding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 8),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
                              borderSide: BorderSide.none,
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
                              borderSide: BorderSide(
                                  color: colorScheme.outline
                                      .withValues(alpha: 0.25)),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
                              borderSide:
                                  BorderSide(color: colorScheme.primary),
                            ),
                            isDense: true,
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(width: 8),

              // Right icons: Miniplayer, Tag Editor, Settings (even spacing).
              _TitleBarIconButton(
                tooltip: 'Miniplayer',
                onPressed: () => MiniplayerDialog.show(context),
                child: Image.asset(
                  'assets/icons/miniplayer.png',
                  width: 18,
                  height: 18,
                  color: colorScheme.onSurface.withValues(alpha: 0.85),
                  errorBuilder: (_, _, _) => Icon(
                    Icons.picture_in_picture_alt_outlined,
                    size: 18,
                    color: colorScheme.onSurface.withValues(alpha: 0.85),
                  ),
                ),
              ),
              const SizedBox(width: 4),
              _TitleBarIconButton(
                tooltip: 'Tag editor',
                onPressed: () {
                  final track = context.read<PlaybackService>().currentTrack;
                  if (track != null) {
                    TagEditorDialog.show(context, track: track);
                  } else {
                    TrackPickerForTagEditorDialog.show(context);
                  }
                },
                child: Image.asset(
                  'assets/icons/tag_editor.png',
                  width: 18,
                  height: 18,
                  color: colorScheme.onSurface.withValues(alpha: 0.85),
                  errorBuilder: (_, _, _) => Icon(
                    Icons.edit_outlined,
                    size: 18,
                    color: colorScheme.onSurface.withValues(alpha: 0.85),
                  ),
                ),
              ),
              const SizedBox(width: 4),
              _TitleBarIconButton(
                tooltip: 'Settings',
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                      builder: (_) => const SettingsScreen()),
                ),
                child: Icon(
                  Icons.settings_outlined,
                  size: 19,
                  color: colorScheme.onSurface.withValues(alpha: 0.85),
                ),
              ),
              const SizedBox(width: 12),
            ],
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Private helper widgets
// ---------------------------------------------------------------------------

/// A single tab button in the title bar.
class _TabButton extends StatelessWidget {
  const _TabButton({
    required this.label,
    required this.isActive,
    required this.onTap,
  });

  final String label;
  final bool isActive;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      mouseCursor: SystemMouseCursors.click,
      hoverDuration: const Duration(milliseconds: 120),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        child: Text(
          label,
          style: TextStyle(
            fontSize: isActive ? 13 : 12,
            fontWeight: isActive ? FontWeight.bold : FontWeight.w500,
            color: isActive ? colorScheme.primary : colorScheme.onSurface.withValues(alpha: 0.7),
            letterSpacing: 0.8,
          ),
        ),
      ),
    );
  }
}

/// Small icon button used for settings / open-file in the title bar.
class _TitleBarIconButton extends StatelessWidget {
  const _TitleBarIconButton({
    required this.child,
    required this.tooltip,
    required this.onPressed,
  });

  final Widget child;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      icon: child,
      tooltip: tooltip,
      onPressed: onPressed,
      splashRadius: 18,
      padding: const EdgeInsets.all(6),
      constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
    );
  }
}

/// Minimize / maximize / close button for the custom window frame.
class _WindowButton extends StatelessWidget {
  const _WindowButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.backgroundColor,
    this.iconColor,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;
  final Color? backgroundColor;
  final Color? iconColor;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Tooltip(
      message: tooltip,
      child: Material(
        color: backgroundColor ?? Colors.transparent,
        child: InkWell(
          onTap: onPressed,
          child: SizedBox(
            width: 44,
            height: 30,
            child: Center(
              child: Icon(
                icon,
                size: 16,
                color: iconColor ?? colorScheme.onSurface,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
