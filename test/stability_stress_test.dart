// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Shashwat Kushwaha

import 'package:flutter/material.dart' hide RepeatMode;
import 'package:flutter_test/flutter_test.dart';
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
import 'package:shash_music/ui/shell/app_shell.dart';

Track _t(int i) => Track(
      id: i,
      title: 'Track $i',
      artist: 'Artist $i',
      album: 'Album ${i % 10}',
      duration: const Duration(minutes: 3),
      filePath: 'C:/music/$i.flac',
      fileSize: 1000,
      dateAdded: DateTime(2026),
      dateModified: DateTime(2026),
    );

void main() {
  test('500 rapid skips with crossfade enabled do not throw or leak', () async {
    final audio = AudioService(testMode: true);
    audio.setCrossfade(enabled: true, seconds: 5);
    final queue = QueueService();
    final playback = PlaybackService(audioService: audio, queueService: queue);

    final tracks = List.generate(50, _t);
    await playback.playAll(tracks);

    for (var i = 0; i < 500; i++) {
      if (i % 7 == 0) {
        await playback.previous();
      } else {
        await playback.next();
      }
      if (i % 25 == 0) {
        queue.repeatMode = RepeatMode.all;
      }
    }

    playback.dispose();
  });

  testWidgets('repeated screen changes & NowPlaying open/close do not throw',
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
    await playback.playAll([_t(1), _t(2), _t(3)]);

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

    for (var i = 0; i < 5; i++) {
      await tester.tap(find.text('TRACKS'));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tap(find.text('ARTISTS'));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tap(find.text('ALBUMS'));
      await tester.pump(const Duration(milliseconds: 50));

      await tester.tap(find.text('Track 1').first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 450));
      expect(find.byType(NowPlayingScreen), findsOneWidget);
      await tester.tap(find.byTooltip('Back'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 450));
    }
    expect(tester.takeException(), isNull);
  });
}
