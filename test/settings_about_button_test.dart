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
import 'package:shash_music/services/playback_service.dart';
import 'package:shash_music/services/queue_service.dart';
import 'package:shash_music/services/scanner_service.dart';
import 'package:shash_music/services/settings_service.dart';
import 'package:shash_music/ui/settings/about_page.dart';
import 'package:shash_music/ui/settings/settings_screen.dart';

void main() {
  testWidgets(
      'Settings About (i) button is >= 40px from right edge, ~44x44, and opens AboutPage',
      (tester) async {
    SharedPreferences.setMockInitialValues({'firstLaunch': false});
    final db = AppDatabase(':memory:');
    final settings = await SettingsService.create();
    final audio = AudioService(testMode: true);
    final queue = QueueService();
    final playback = PlaybackService(audioService: audio, queueService: queue);
    final scanner = ScannerService(
      database: db,
      appDirs: AppDirs(),
      settingsService: settings,
    );
    addTearDown(() {
      playback.dispose();
      scanner.dispose();
      db.dispose();
    });

    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: settings),
          ChangeNotifierProvider.value(value: playback),
          ChangeNotifierProvider.value(value: scanner),
          Provider.value(value: db),
        ],
        child: MaterialApp(
          theme: ShashMusicTheme.build(),
          home: const SettingsScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final aboutBtn = find.byTooltip('About');
    expect(aboutBtn, findsOneWidget);
    final rect = tester.getRect(aboutBtn);
    expect(rect.width, 44.0);
    expect(rect.height, 44.0);
    expect(1280.0 - rect.right, greaterThanOrEqualTo(40.0));

    await tester.tap(aboutBtn);
    await tester.pumpAndSettle();
    expect(find.byType(AboutPage), findsOneWidget);
  });
}
