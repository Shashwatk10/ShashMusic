// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Shashwat Kushwaha

import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:media_kit/media_kit.dart';
import 'package:provider/provider.dart';
import 'package:screen_retriever/screen_retriever.dart';
import 'package:window_manager/window_manager.dart';

import 'package:shash_music/core/app.dart';
import 'package:shash_music/core/di.dart';
import 'package:shash_music/services/app_logger.dart';

void main(List<String> args) async {
  WidgetsFlutterBinding.ensureInitialized();
  // Bounded cover-art memory cache for smooth scrolling without GPU bloat.
  PaintingBinding.instance.imageCache.maximumSize = 500;
  PaintingBinding.instance.imageCache.maximumSizeBytes = 128 * 1024 * 1024;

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
  final isolateErrorPort = RawReceivePort((dynamic pair) {
    if (pair is List && pair.length >= 2) {
      AppLogger.log('Isolate error: ${pair[0]}', null,
          StackTrace.fromString('${pair[1]}'));
    } else {
      AppLogger.log('Isolate error: $pair');
    }
  });
  Isolate.current.addErrorListener(isolateErrorPort.sendPort);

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

  final savedSize = di != null && di.settingsService.hasWindowState
      ? Size(
          di.settingsService.windowWidth.clamp(800.0, 3840.0),
          di.settingsService.windowHeight.clamp(560.0, 2160.0),
        )
      : const Size(1440, 900);

  final windowOptions = WindowOptions(
    size: savedSize,
    minimumSize: const Size(800, 560),
    backgroundColor: const Color(0xFF141318),
    title: 'Shash Music',
    titleBarStyle: TitleBarStyle.hidden,
  );

  await windowManager.waitUntilReadyToShow(windowOptions, () async {
    final s = di?.settingsService;
    if (s == null || !s.hasWindowState || s.windowMaximized) {
      await windowManager.maximize();
    } else {
      final bounds = await _clampToDisplays(
        Rect.fromLTWH(s.windowX, s.windowY, savedSize.width, savedSize.height),
      );
      await windowManager.setBounds(bounds);
    }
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

Future<Rect> _clampToDisplays(Rect desired) async {
  try {
    final displays = await screenRetriever.getAllDisplays();
    if (displays.isEmpty) return desired;
    // Find a display that intersects or fall back to primary.
    Display target = displays.first;
    for (final d in displays) {
      final pos = d.visiblePosition ?? Offset.zero;
      final size = d.visibleSize ?? d.size;
      final rect = pos & size;
      if (rect.overlaps(desired)) {
        target = d;
        break;
      }
    }
    final visPos = target.visiblePosition ?? Offset.zero;
    final visSize = target.visibleSize ?? target.size;
    final w = desired.width.clamp(960.0, visSize.width);
    final h = desired.height.clamp(600.0, visSize.height);
    final x = desired.left.clamp(visPos.dx, (visPos.dx + visSize.width - w).clamp(visPos.dx, double.infinity));
    final y = desired.top.clamp(visPos.dy, (visPos.dy + visSize.height - h).clamp(visPos.dy, double.infinity));
    return Rect.fromLTWH(x, y, w, h);
  } catch (_) {
    return desired;
  }
}
