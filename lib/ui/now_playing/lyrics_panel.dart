// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Shashwat Kushwaha

import 'package:flutter/material.dart';

enum TrackLyricsMode { global, on, off }

/// Per-track lyrics control popup (Lyrics Global/On/Off, Offset slider, Reset, Close).
class LyricsControlPanel extends StatelessWidget {
  const LyricsControlPanel({
    super.key,
    required this.mode,
    required this.globalEnabled,
    required this.offsetSeconds,
    required this.onModeChanged,
    required this.onOffsetChanged,
    required this.onReset,
  });

  final TrackLyricsMode mode;
  final bool globalEnabled;
  final double offsetSeconds;
  final ValueChanged<TrackLyricsMode> onModeChanged;
  final ValueChanged<double> onOffsetChanged;
  final VoidCallback onReset;

  String get _modeLabel => switch (mode) {
        TrackLyricsMode.global => 'Global (${globalEnabled ? "On" : "Off"})',
        TrackLyricsMode.on => 'On',
        TrackLyricsMode.off => 'Off',
      };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Dialog(
      backgroundColor: colorScheme.surfaceContainerHigh,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 360),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    'Lyrics control panel',
                    style: theme.textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.w600),
                  ),
                  const Spacer(),
                  IconButton(
                    icon: const Icon(Icons.refresh, size: 18),
                    tooltip: 'Reset',
                    onPressed: onReset,
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, size: 18),
                    tooltip: 'Close',
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const Divider(),
              const SizedBox(height: 8),
              Row(
                children: [
                  const Text('Lyrics'),
                  const Spacer(),
                  OutlinedButton(
                    onPressed: () {
                      final next = switch (mode) {
                        TrackLyricsMode.global => TrackLyricsMode.on,
                        TrackLyricsMode.on => TrackLyricsMode.off,
                        TrackLyricsMode.off => TrackLyricsMode.global,
                      };
                      onModeChanged(next);
                    },
                    child: Text(_modeLabel),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  const Text('Offset'),
                  const Spacer(),
                  Text('${offsetSeconds.toStringAsFixed(1)}s'),
                ],
              ),
              Slider(
                value: offsetSeconds.clamp(-10.0, 10.0),
                min: -10.0,
                max: 10.0,
                divisions: 40,
                onChanged: onOffsetChanged,
              ),
              const SizedBox(height: 4),
              Text(
                'Applies to this track only.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurface.withValues(alpha: 0.6),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
