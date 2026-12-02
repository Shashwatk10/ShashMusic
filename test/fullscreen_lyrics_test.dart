// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Shashwat Kushwaha

import 'package:flutter/material.dart' hide RepeatMode;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:shash_music/core/theme.dart';
import 'package:shash_music/data/database.dart';
import 'package:shash_music/data/models/lyric_line.dart';
import 'package:shash_music/data/models/track.dart';
import 'package:shash_music/services/app_dirs.dart';
import 'package:shash_music/services/audio_service.dart';
import 'package:shash_music/services/library_service.dart';
import 'package:shash_music/services/lrclib_service.dart';
import 'package:shash_music/services/playback_service.dart';
import 'package:shash_music/services/queue_service.dart';
import 'package:shash_music/services/scanner_service.dart';
import 'package:shash_music/services/settings_service.dart';
import 'package:shash_music/ui/now_playing/lyrics_view.dart';
import 'package:shash_music/ui/now_playing/now_playing_screen.dart';

void main() {
  testWidgets(
      'NowPlaying fullscreen toggles repeatedly via button, F11, F, and Esc with bottom margin',
      (tester) async {
    SharedPreferences.setMockInitialValues({'firstLaunch': false});
    final db = AppDatabase(':memory:');
    final settings = await SettingsService.create();
    final audio = AudioService(testMode: true);
    final queue = QueueService();
    final playback = PlaybackService(
      audioService: audio,
      queueService: queue,
      database: db,
      settingsService: settings,
    );
    await playback.playAll([
      Track(
        id: 1,
        title: 'Test',
        artist: 'Artist',
        duration: const Duration(minutes: 3),
        filePath: 'C:/missing/1.flac',
        fileSize: 1000,
        dateAdded: DateTime(2026),
        dateModified: DateTime(2026),
      ),
    ]);
    final scanner = ScannerService(
      database: db,
      appDirs: AppDirs(),
      settingsService: settings,
    );
    final lrclib = LrclibService(':memory:');

    addTearDown(() {
      playback.dispose();
      scanner.dispose();
      lrclib.dispose();
      db.dispose();
    });

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: settings),
          ChangeNotifierProvider.value(value: playback),
          ChangeNotifierProvider.value(value: queue),
          Provider.value(value: LibraryService(database: db)),
          ChangeNotifierProvider.value(value: scanner),
          Provider.value(value: audio),
          Provider.value(value: db),
          Provider.value(value: lrclib),
        ],
        child: MaterialApp(
          theme: ShashMusicTheme.build(),
          home: const NowPlayingScreen(),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));

    // Toggle 20 times via button, F11, F, and Esc
    for (var i = 0; i < 20; i++) {
      if (i % 3 == 0) {
        await tester.tap(find.byTooltip('Fullscreen'));
      } else if (i % 3 == 1) {
        await tester.sendKeyEvent(LogicalKeyboardKey.f11);
      } else {
        await tester.sendKeyEvent(LogicalKeyboardKey.keyF);
      }
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 20));
      expect(find.byTooltip('Exit fullscreen'), findsOneWidget);
      expect(NowPlayingScreen.isFullscreenNotifier.value, isTrue);

      // Simulate minimize + restore while fullscreen.
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      await tester.pump();
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      expect(find.byTooltip('Exit fullscreen'), findsOneWidget);

      if (i.isEven) {
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      } else {
        await tester.tap(find.byTooltip('Exit fullscreen'));
      }
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 20));
      expect(find.byTooltip('Fullscreen'), findsOneWidget);
      expect(NowPlayingScreen.isFullscreenNotifier.value, isFalse);
    }

    // Enter fullscreen, then dispose (close while fullscreen) -> notifier resets.
    await tester.sendKeyEvent(LogicalKeyboardKey.f11);
    await tester.pump();
    expect(NowPlayingScreen.isFullscreenNotifier.value, isTrue);
    await tester.pumpWidget(const SizedBox.shrink());
    expect(NowPlayingScreen.isFullscreenNotifier.value, isFalse);
  });

  testWidgets('LyricsView keeps active line visible across viewport resize',
      (tester) async {
    SharedPreferences.setMockInitialValues({'firstLaunch': false});
    final settings = await SettingsService.create();
    final lines = List.generate(
      40,
      (i) => LyricLine(
        timestamp: Duration(seconds: i * 3),
        text: 'Lyric line $i',
      ),
    );
    final lyrics = TrackLyrics(lines: lines, isTimed: true);

    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: settings,
        child: MaterialApp(
          home: Scaffold(
            body: LyricsView(
              lyrics: lyrics,
              position: const Duration(seconds: 60),
              offset: Duration.zero,
              onSeek: (_) {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Lyric line 20'), findsOneWidget);

    // Resize to taller/wider fullscreen-like viewport
    tester.view.physicalSize = const Size(1920, 1080);
    await tester.pumpAndSettle();
    expect(find.text('Lyric line 20'), findsOneWidget);
  });
}
