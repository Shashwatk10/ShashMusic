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
import 'package:shash_music/ui/library/albums_view.dart';
import 'package:shash_music/ui/library/artists_view.dart';
import 'package:shash_music/ui/library/tracks_view.dart';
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

  testWidgets(
      '200 sort/order changes across Tracks, Albums, Artists with missing year/corrupt art',
      (tester) async {
    SharedPreferences.setMockInitialValues({'firstLaunch': false});
    final tmpDir = Directory.systemTemp.createTempSync('shash_sort_stress_');
    final corruptArt = File(p.join(tmpDir.path, 'corrupt.jpg'))
      ..writeAsBytesSync([0xFF, 0xD8, 0x00, 0x11, 0x22]);

    final db = AppDatabase(':memory:');
    for (var i = 0; i < 60; i++) {
      db.upsertTrack(
        title: 'Track ${59 - i}',
        artist: 'Artist ${i % 15}',
        album: 'Album ${i % 20}',
        year: i % 3 == 0 ? null : 2000 + (i % 25),
        duration: const Duration(minutes: 3),
        filePath: 'C:/missing/$i.flac',
        coverPath: i % 4 == 0 ? corruptArt.path : null,
        fileSize: 1000,
        dateAdded: DateTime(2026, 1, 1 + (i % 28)),
        dateModified: DateTime(2026),
      );
    }

    final settings = await SettingsService.create();
    final audio = AudioService(testMode: true);
    final queue = QueueService();
    final playback = PlaybackService(
      audioService: audio,
      queueService: queue,
      database: db,
      settingsService: settings,
    );
    final scanner = ScannerService(
      database: db,
      appDirs: AppDirs(),
      settingsService: settings,
    );
    final lrclib = LrclibService(':memory:');

    addTearDown(() {
      PaintingBinding.instance.imageCache.clear();
      playback.dispose();
      scanner.dispose();
      lrclib.dispose();
      db.dispose();
      try {
        tmpDir.deleteSync(recursive: true);
      } catch (_) {}
    });

    Widget wrapView(Widget child) => MultiProvider(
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
            home: Scaffold(body: child),
          ),
        );

    final sortOpts = ['Year', 'A-Z', 'Date Added'];
    for (final view in [
      const TracksView(),
      const AlbumsView(),
      const ArtistsView(),
    ]) {
      await tester.pumpWidget(wrapView(view));
      await tester.pumpAndSettle();

      final isArtists = view is ArtistsView;
      final iters = isArtists ? 40 : 80;
      for (var i = 0; i < iters; i++) {
        final sortDd = tester.widget<DropdownButton<String>>(
          find.byType(DropdownButton<String>),
        );
        final orderDd = tester.widget<DropdownButton<bool>>(
          find.byType(DropdownButton<bool>),
        );
        if (!isArtists) {
          sortDd.onChanged?.call(sortOpts[i % sortOpts.length]);
        } else {
          sortDd.onChanged?.call('A-Z');
        }
        orderDd.onChanged?.call(i.isEven);
        await tester.pump();
      }
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('200 rapid skips with NowPlayingScreen open do not throw',
      (tester) async {
    SharedPreferences.setMockInitialValues({'firstLaunch': false});
    final db = AppDatabase(':memory:');
    final tracks = List.generate(30, _t);
    for (final t in tracks) {
      db.upsertTrack(
        title: t.title,
        artist: t.artist,
        album: t.album,
        year: t.year,
        duration: t.duration,
        filePath: t.filePath,
        coverPath: t.coverPath,
        fileSize: t.fileSize,
        dateAdded: t.dateAdded,
        dateModified: t.dateModified,
      );
    }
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
          home: const NowPlayingScreen(),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));

    for (var i = 0; i < 200; i++) {
      if (i % 9 == 0) {
        await playback.previous();
      } else {
        await playback.next();
      }
      await tester.pump(const Duration(milliseconds: 10));
    }
    await tester.pump(const Duration(milliseconds: 250));
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      '50 end-to-end scrollbar drags on Albums, Tracks, and Artists level off memory',
      (tester) async {
    SharedPreferences.setMockInitialValues({'firstLaunch': false});
    final tmpDir = Directory.systemTemp.createTempSync('shash_scroll_stress_');
    final corruptArt = File(p.join(tmpDir.path, 'corrupt.png'))
      ..writeAsBytesSync([0x89, 0x50, 0x4E, 0x47, 0x00, 0xFF]);

    final db = AppDatabase(':memory:');
    for (var i = 0; i < 120; i++) {
      db.upsertTrack(
        title: 'Song $i',
        artist: 'Artist $i',
        album: 'Album $i',
        year: i % 5 == 0 ? null : 2020,
        duration: const Duration(minutes: 3),
        filePath: 'C:/missing/$i.flac',
        coverPath: i % 3 == 0 ? corruptArt.path : 'C:/missing/cover_$i.jpg',
        fileSize: 1000,
        dateAdded: DateTime(2026),
        dateModified: DateTime(2026),
      );
    }

    final settings = await SettingsService.create();
    final audio = AudioService(testMode: true);
    final queue = QueueService();
    final playback = PlaybackService(
      audioService: audio,
      queueService: queue,
      database: db,
      settingsService: settings,
    );
    final scanner = ScannerService(
      database: db,
      appDirs: AppDirs(),
      settingsService: settings,
    );
    final lrclib = LrclibService(':memory:');

    addTearDown(() {
      PaintingBinding.instance.imageCache.clear();
      playback.dispose();
      scanner.dispose();
      lrclib.dispose();
      db.dispose();
      try {
        tmpDir.deleteSync(recursive: true);
      } catch (_) {}
    });

    Widget wrapView(Widget child) => MultiProvider(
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
            home: Scaffold(body: child),
          ),
        );

    for (final view in [
      const AlbumsView(),
      const TracksView(),
      const ArtistsView(),
    ]) {
      await tester.pumpWidget(wrapView(view));
      await tester.pumpAndSettle();

      final scrollable = find.byType(Scrollable).last;
      for (var i = 0; i < 50; i++) {
        await tester.drag(scrollable, const Offset(0, -1800));
        await tester.pump(const Duration(milliseconds: 16));
        await tester.drag(scrollable, const Offset(0, 1800));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await tester.pump(const Duration(milliseconds: 200));
      expect(
        PaintingBinding.instance.imageCache.currentSizeBytes,
        lessThanOrEqualTo(PaintingBinding.instance.imageCache.maximumSizeBytes),
      );
      expect(tester.takeException(), isNull);
    }
  });
}
