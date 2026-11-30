// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Shashwat Kushwaha

import 'dart:async';
import 'dart:io';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:media_kit/media_kit.dart';
import 'package:provider/provider.dart';
import 'package:window_manager/window_manager.dart';

import 'package:shash_music/core/app.dart';
import 'package:shash_music/core/di.dart';
import 'package:shash_music/services/app_logger.dart';

void main(List<String> args) async {
  WidgetsFlutterBinding.ensureInitialized();
  MediaKit.ensureInitialized();
  await windowManager.ensureInitialized();

  final di = await DI.initialize();

  FlutterError.onError = (details) {
    AppLogger.log('FlutterError', details.exception, details.stack);
    FlutterError.presentError(details);
  };
  PlatformDispatcher.instance.onError = (error, stack) {
    AppLogger.log('Unhandled platform error', error, stack);
    return true;
  };

  // Start the widget tree BEFORE showing the window so the first painted frame
  // is already dark (#141318) and never flashes or hangs on a white screen.
  runApp(
    MultiProvider(
      providers: di.providers,
      child: const ShashMusicApp(),
    ),
  );

  const windowOptions = WindowOptions(
    size: Size(1440, 900),
    minimumSize: Size(960, 600),
    backgroundColor: Color(0xFF141318),
    title: 'Shash Music',
    titleBarStyle: TitleBarStyle.hidden,
  );

  await windowManager.waitUntilReadyToShow(windowOptions, () async {
    await windowManager.show();
    await windowManager.focus();
  });

  // Restore queue/volume or open CLI file asynchronously after UI is visible.
  if (args.isNotEmpty && File(args.first).existsSync()) {
    unawaited(() async {
      final track = await di.scannerService.readTrackMetadata(args.first);
      if (track != null) {
        await di.playbackService.play(track);
      }
    }());
  } else {
    unawaited(di.playbackService.restoreState());
    if (di.settingsService.refreshOnLaunch) {
      unawaited(di.scannerService.scan());
    }
  }
}
