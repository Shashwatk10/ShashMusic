// SPDX-License-Identifier: GPL-3.0-only
// Copyright 2026 Shashwat Kushwaha

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:shash_music/core/theme.dart';
import 'package:shash_music/services/settings_service.dart';
import 'package:shash_music/ui/shell/app_shell.dart';
import 'package:shash_music/ui/widgets/miniplayer_dialog.dart';

/// Root application widget for Shash Music.
class ShashMusicApp extends StatelessWidget {
  const ShashMusicApp({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<SettingsService>(
      builder: (context, settings, _) {
        final theme = ShashMusicTheme.build(
          accentColor: settings.accentColor,
          brightness: settings.resolvedBrightness(context),
          amoledBlack: settings.amoledBlack,
        );

        return MaterialApp(
          title: 'Shash Music',
          debugShowCheckedModeBanner: false,
          theme: theme,
          builder: (context, child) => RepaintBoundary(
            key: MiniplayerDialog.captureKey,
            child: child ?? const SizedBox.shrink(),
          ),
          home: const AppShell(),
        );
      },
    );
  }
}
