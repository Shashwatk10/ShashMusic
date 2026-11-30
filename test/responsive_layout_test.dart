// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Shashwat Kushwaha

import 'package:flutter/material.dart';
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
import 'package:shash_music/ui/settings/about_page.dart';
import 'package:shash_music/ui/settings/settings_screen.dart';
import 'package:shash_music/ui/shell/app_shell.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const sizes = [
    Size(960, 600),
    Size(1366, 768),
    Size(1440, 900),
    Size(3840, 2160),
  ];

  testWidgets('AppShell, SettingsScreen, and AboutPage have no overflow at all sizes',
      (tester) async {
    SharedPreferences.setMockInitialValues({'firstLaunch': false});

    final db = AppDatabase(':memory:');
    // Insert a track with very long title, many artists, and missing tags.
    db.upsertArtist(name: 'Artist One, Artist Two, Artist Three, Artist Four');
    db.upsertAlbum(
      title: 'A Very Long Album Name That Might Overflow Narrow Cards',
      artist: 'Artist One, Artist Two, Artist Three, Artist Four',
    );
    db.upsertTrack(
      title: 'An Extremely Long Song Title With Many Words To Test Ellipsis Handling',
      artist: 'Artist One, Artist Two, Artist Three, Artist Four, Artist Five',
      album: 'A Very Long Album Name That Might Overflow Narrow Cards',
      duration: const Duration(minutes: 4, seconds: 12),
      filePath: r'C:\nonexistent\song.flac',
      fileSize: 1024000,
      dateAdded: DateTime(2026),
      dateModified: DateTime(2026),
    );

    final settings = await SettingsService.create();
    final appDirs = AppDirs();
    final audio = AudioService(testMode: true);
    final queue = QueueService();
    final playback = PlaybackService(
      audioService: audio,
      queueService: queue,
      database: db,
      settingsService: settings,
    );
    final library = LibraryService(database: db);
    final scanner = ScannerService(
      database: db,
      appDirs: appDirs,
      settingsService: settings,
    );
    final lrclib = LrclibService(':memory:');

    addTearDown(() {
      playback.dispose();
      scanner.dispose();
      lrclib.dispose();
      db.dispose();
    });

    Widget wrap(Widget child) => MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: settings),
            ChangeNotifierProvider.value(value: playback),
            ChangeNotifierProvider.value(value: queue),
            Provider.value(value: library),
            ChangeNotifierProvider.value(value: scanner),
            Provider.value(value: audio),
            Provider.value(value: db),
            Provider.value(value: lrclib),
          ],
          child: MaterialApp(
            theme: ShashMusicTheme.build(),
            home: child,
          ),
        );

    for (final size in sizes) {
      await tester.binding.setSurfaceSize(size);
      await tester.pumpWidget(wrap(const AppShell()));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'AppShell overflow at $size');

      await tester.pumpWidget(wrap(const SettingsScreen()));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'SettingsScreen overflow at $size');

      await tester.pumpWidget(wrap(const AboutPage()));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'AboutPage overflow at $size');
    }

    await tester.binding.setSurfaceSize(null);
  });
}
