// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Shashwat Kushwaha

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:shash_music/services/playback_service.dart';
import 'package:shash_music/services/queue_service.dart';

/// Queue dialog ("Now playing") showing relative track positions, animated
/// equalizer icon on the current track, drag-to-reorder, and remove button.
class QueueDialog extends StatefulWidget {
  const QueueDialog({super.key});

  static Future<void> show(BuildContext context) {
    return showDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.6),
      builder: (_) => const QueueDialog(),
    );
  }

  @override
  State<QueueDialog> createState() => _QueueDialogState();
}

class _QueueDialogState extends State<QueueDialog> {
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollController.hasClients) return;
      final currentIndex = context.read<QueueService>().currentIndex;
      if (currentIndex > 2) {
        final offset = ((currentIndex - 2) * 48.0).clamp(
          0.0,
          _scrollController.position.maxScrollExtent,
        );
        _scrollController.jumpTo(offset);
      }
    });
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final queueService = context.watch<QueueService>();
    final playback = context.watch<PlaybackService>();
    final queue = queueService.queue;
    final currentIndex = queueService.currentIndex;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Dialog(
      backgroundColor: colorScheme.surfaceContainerHigh,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      insetPadding: const EdgeInsets.symmetric(horizontal: 64, vertical: 48),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1120, maxHeight: 720),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 20, 24, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Now playing',
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${queue.length} ${queue.length == 1 ? 'Track' : 'Tracks'}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurface.withValues(alpha: 0.65),
                    ),
                  ),
                ],
              ),
            ),
            Divider(
              height: 1,
              color: colorScheme.outlineVariant.withValues(alpha: 0.35),
            ),
            Expanded(
              child: queue.isEmpty
                  ? Center(
                      child: Text(
                        'Queue is empty',
                        style: TextStyle(
                          color: colorScheme.onSurface.withValues(alpha: 0.5),
                        ),
                      ),
                    )
                  : ReorderableListView.builder(
                      scrollController: _scrollController,
                      buildDefaultDragHandles: false,
                      itemCount: queue.length,
                      onReorder: queueService.reorder,
                      itemBuilder: (context, index) {
                        final track = queue[index];
                        final isCurrent = index == currentIndex;
                        final rel = index - currentIndex;
                        final relLabel = rel > 0 ? '+$rel' : '$rel';

                        return Container(
                          key: ValueKey('q_${track.filePath}_$index'),
                          height: 48,
                          decoration: BoxDecoration(
                            color: isCurrent
                                ? colorScheme.primary.withValues(alpha: 0.08)
                                : null,
                            border: Border(
                              bottom: BorderSide(
                                color: colorScheme.outlineVariant
                                    .withValues(alpha: 0.25),
                              ),
                            ),
                          ),
                          child: InkWell(
                            onTap: () => playback.playAt(index),
                            child: Padding(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 16),
                              child: Row(
                                children: [
                                  SizedBox(
                                    width: 48,
                                    child: Center(
                                      child: isCurrent
                                          ? _EqualizerIcon(
                                              active: playback.isPlaying,
                                              color: colorScheme.onSurface,
                                            )
                                          : Text(
                                              relLabel,
                                              style: theme.textTheme.bodySmall
                                                  ?.copyWith(
                                                color: colorScheme.onSurface
                                                    .withValues(alpha: 0.65),
                                              ),
                                            ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    flex: 3,
                                    child: Text(
                                      track.title,
                                      style:
                                          theme.textTheme.bodyMedium?.copyWith(
                                        fontWeight: isCurrent
                                            ? FontWeight.w600
                                            : FontWeight.normal,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  const SizedBox(width: 16),
                                  Expanded(
                                    flex: 2,
                                    child: Text(
                                      track.artist,
                                      style: theme.textTheme.bodySmall?.copyWith(
                                        color: colorScheme.onSurface
                                            .withValues(alpha: 0.75),
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  ReorderableDragStartListener(
                                    index: index,
                                    child: const Padding(
                                      padding: EdgeInsets.all(8),
                                      child: Icon(Icons.drag_handle, size: 18),
                                    ),
                                  ),
                                  IconButton(
                                    icon: const Icon(Icons.remove, size: 18),
                                    tooltip: 'Remove from queue',
                                    onPressed: () =>
                                        queueService.removeAt(index),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EqualizerIcon extends StatefulWidget {
  const _EqualizerIcon({required this.active, required this.color});

  final bool active;
  final Color color;

  @override
  State<_EqualizerIcon> createState() => _EqualizerIconState();
}

class _EqualizerIconState extends State<_EqualizerIcon>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 650),
    );
    if (widget.active) _controller.repeat(reverse: true);
  }

  @override
  void didUpdateWidget(covariant _EqualizerIcon oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active != oldWidget.active) {
      if (widget.active) {
        _controller.repeat(reverse: true);
      } else {
        _controller.stop();
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final v = widget.active ? _controller.value : 0.4;
        return Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            _bar(6 + 10 * v),
            const SizedBox(width: 2),
            _bar(16 - 8 * v),
            const SizedBox(width: 2),
            _bar(8 + 8 * (1 - v)),
          ],
        );
      },
    );
  }

  Widget _bar(double height) => Container(
        width: 4,
        height: height,
        decoration: BoxDecoration(
          color: widget.color,
          borderRadius: BorderRadius.circular(1),
        ),
      );
}
