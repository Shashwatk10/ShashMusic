// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Shashwat Kushwaha

import 'dart:io';

import 'package:flutter/material.dart' hide RepeatMode;
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:shash_music/core/theme.dart';
import 'package:shash_music/data/database.dart';
import 'package:shash_music/data/models/track.dart';
import 'package:shash_music/services/app_dirs.dart';
import 'package:shash_music/services/audio_service.dart';
import 'package:shash_music/services/library_service.dart';
import 'package:shash_music/services/lrclib_service.dart';
import 'package:shash_music/services/playback_service.dart';
import 'package:shash_music/services/queue_service.dart';
import 'package:shash_music/services/scanner_service.dart';
import 'package:shash_music/services/settings_service.dart';
import 'package:shash_music/ui/now_playing/now_playing_screen.dart';

Track _track() => Track(
      id: 1,
      title: 'Test Track',
      artist: 'Test Artist',
      album: 'Test Album',
      duration: const Duration(minutes: 3),
      filePath: 'C:/missing/1.flac',
      fileSize: 1000,
      dateAdded: DateTime(2026),
      dateModified: DateTime(2026),
    );

void main() {
  testWidgets(
      'Now Playing background arrows cycle fluid/gradient without opening picker and persist',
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
    await playback.playAll([_track()]);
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

    expect(settings.nowPlayingBgMode, 'fluid');

    final nextBtn = find.byTooltip('Next background style');
    final prevBtn = find.byTooltip('Previous background style');

    // Cycle forward rapidly without saved image -> only fluid & gradient.
    await tester.tap(nextBtn);
    await tester.pump();
    expect(settings.nowPlayingBgMode, 'gradient');

    await tester.tap(nextBtn);
    await tester.pump();
    expect(settings.nowPlayingBgMode, 'fluid');

    for (var i = 0; i < 10; i++) {
      await tester.tap(prevBtn);
      await tester.pump();
    }
    expect(settings.nowPlayingBgMode, 'fluid');
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'Now Playing background arrows include image mode only when saved image exists',
      (tester) async {
    final tmpDir = Directory.systemTemp.createTempSync('shash_bg_test_');
    final imgFile = File(p.join(tmpDir.path, 'bg.png'))
      ..writeAsBytesSync([0x89, 0x50, 0x4E, 0x47]);

    SharedPreferences.setMockInitialValues({
      'firstLaunch': false,
      'nowPlayingBgImagePath': imgFile.path,
    });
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
    await playback.playAll([_track()]);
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
      try {
        tmpDir.deleteSync(recursive: true);
      } catch (_) {}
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

    final nextBtn = find.byTooltip('Next background style');
    await tester.tap(nextBtn);
    await tester.pump();
    expect(settings.nowPlayingBgMode, 'gradient');

    await tester.tap(nextBtn);
    await tester.pump();
    expect(settings.nowPlayingBgMode, 'image');

    // Delete the file on disk: next cycle must skip image and land on fluid.
    imgFile.deleteSync();
    await tester.tap(nextBtn);
    await tester.pump();
    expect(settings.nowPlayingBgMode, 'fluid');
    expect(tester.takeException(), isNull);
  });
}
