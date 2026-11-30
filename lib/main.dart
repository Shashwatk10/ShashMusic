// SPDX-License-Identifier: GPL-3.0-only
// Copyright 2026 Shashwat Kushwaha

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

  final di = await DI.initialize();

  FlutterError.onError = (details) {
    AppLogger.log('FlutterError', details.exception, details.stack);
    FlutterError.presentError(details);
  };
  PlatformDispatcher.instance.onError = (error, stack) {
    AppLogger.log('Unhandled platform error', error, stack);
    return true;
  };

  if (args.isNotEmpty && File(args.first).existsSync()) {
    final track = await di.scannerService.readTrackMetadata(args.first);
    if (track != null) {
      await di.playbackService.play(track);
    }
  } else if (di.settingsService.refreshOnLaunch) {
    di.scannerService.scan();
  }

  runApp(
    MultiProvider(
      providers: di.providers,
      child: const ShashMusicApp(),
    ),
  );
}
