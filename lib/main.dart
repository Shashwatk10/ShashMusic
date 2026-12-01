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
  // Generous cover-art memory cache for hitch-free scrolling.
  PaintingBinding.instance.imageCache.maximumSize = 2000;
  PaintingBinding.instance.imageCache.maximumSizeBytes = 256 * 1024 * 1024;

  final localAppData = Platform.environment['LOCALAPPDATA'];
  if (localAppData != null && localAppData.isNotEmpty) {
    AppLogger.initialize('$localAppData\\ShashMusic\\shash_music.log');
  }

  FlutterError.onError = (details) {
    AppLogger.log('FlutterError', details.exception, details.stack);
    FlutterError.presentError(details);
  };
  PlatformDispatcher.instance.onError = (error, stack) {
    AppLogger.log('Unhandled platform error', error, stack);
    return true;
  };

  MediaKit.ensureInitialized();
  await windowManager.ensureInitialized();

  DI? di;
  Object? startupError;
  try {
    di = await DI.initialize();
  } catch (e, st) {
    AppLogger.log('DI.initialize failed', e, st);
    startupError = e;
  }

  if (di == null) {
    runApp(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData.dark(useMaterial3: true),
        home: Scaffold(
          backgroundColor: const Color(0xFF141318),
          body: Center(
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.error_outline, size: 48, color: Colors.redAccent),
                  const SizedBox(height: 16),
                  const Text(
                    'Shash Music could not open its library database.',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Close any other running Shash Music process in Task Manager and try again.\n\n$startupError',
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  } else {
    runApp(
      MultiProvider(
        providers: di.providers,
        child: const ShashMusicApp(),
      ),
    );
  }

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

  final initializedDi = di;
  if (initializedDi != null) {
    if (args.isNotEmpty && File(args.first).existsSync()) {
      unawaited(() async {
        final track =
            await initializedDi.scannerService.readTrackMetadata(args.first);
        if (track != null) {
          await initializedDi.playbackService.play(track);
        }
      }());
    } else {
      unawaited(initializedDi.playbackService.restoreState());
      if (initializedDi.settingsService.refreshOnLaunch) {
        unawaited(initializedDi.scannerService.scan());
      }
    }
  }
}
