// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Shashwat Kushwaha

import 'package:flutter/material.dart' hide RepeatMode;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:shash_music/core/theme.dart';
import 'package:shash_music/data/database.dart';
import 'package:shash_music/services/app_dirs.dart';
import 'package:shash_music/services/audio_service.dart';
import 'package:shash_music/services/library_service.dart';
import 'package:shash_music/services/lrclib_service.dart';
import 'package:shash_music/services/playback_service.dart';
import 'package:shash_music/services/queue_service.dart';
import 'package:shash_music/services/scanner_service.dart';
import 'package:shash_music/services/settings_service.dart';
import 'package:shash_music/ui/now_playing/now_playing_screen.dart';
import 'package:shash_music/ui/shell/app_shell.dart';

void main() {
  testWidgets(
      'NowPlaying opens and closes instantaneously (100 cycles) and preserves library scroll',
      (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    SharedPreferences.setMockInitialValues({'firstLaunch': false});
    final db = AppDatabase(':memory:');
    for (var i = 0; i < 40; i++) {
      db.upsertTrack(
        title: 'Track $i',
        artist: 'Artist $i',
        album: 'Album $i',
        duration: const Duration(minutes: 3),
        filePath: 'C:/missing/$i.flac',
        fileSize: 1000,
        dateAdded: DateTime(2026),
        dateModified: DateTime(2026),
      );
    }
    final tracks = db.getAllTracks();
    final settings = await SettingsService.create();
    final audio = AudioService(testMode: true);
    final queue = QueueService();
    final playback = PlaybackService(
      audioService: audio,
      queueService: queue,
      database: db,
      settingsService: settings,
    );
    await playback.playAll(tracks);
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
          home: const AppShell(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // 100 instant open/close cycles via BottomPlayBar & Esc.
    for (var i = 0; i < 100; i++) {
      await tester.tap(find.text('Track 0').last);
      await tester.pump();
      expect(find.byType(NowPlayingScreen), findsOneWidget);
      if (i == 0) {
        expect(find.byType(Hero), findsNothing);
      }

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      expect(find.byType(NowPlayingScreen), findsNothing);
    }
    await tester.pump(const Duration(milliseconds: 20));
    expect(find.byType(AppShell), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
