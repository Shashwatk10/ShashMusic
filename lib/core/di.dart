// SPDX-License-Identifier: GPL-3.0-only
// Copyright 2026 Shashwat Kushwaha

import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';
import 'package:smtc_windows/smtc_windows.dart';

import 'package:shash_music/data/database.dart';
import 'package:shash_music/services/app_dirs.dart';
import 'package:shash_music/services/app_logger.dart';
import 'package:shash_music/services/audio_service.dart';
import 'package:shash_music/services/library_service.dart';
import 'package:shash_music/services/lrclib_service.dart';
import 'package:shash_music/services/playback_service.dart';
import 'package:shash_music/services/queue_service.dart';
import 'package:shash_music/services/scanner_service.dart';
import 'package:shash_music/services/settings_service.dart';

/// Lightweight dependency‑injection container.
///
/// Call [DI.initialize] once at startup; the returned instance exposes a
/// [providers] list suitable for [MultiProvider].
class DI {
  DI._({
    required this.appDirs,
    required this.database,
    required this.settingsService,
    required this.audioService,
    required this.playbackService,
    required this.queueService,
    required this.libraryService,
    required this.scannerService,
    required this.lrclibService,
  });

  final AppDirs appDirs;
  final AppDatabase database;
  final SettingsService settingsService;
  final AudioService audioService;
  final PlaybackService playbackService;
  final QueueService queueService;
  final LibraryService libraryService;
  final ScannerService scannerService;
  final LrclibService lrclibService;

  /// Creates and wires up every service.
  static Future<DI> initialize() async {
    final appDirs = AppDirs();
    await appDirs.initialize();
    AppLogger.initialize(appDirs.logFile);
    try {
      await SMTCWindows.initialize();
    } catch (e, st) {
      AppLogger.log('SMTCWindows.initialize failed', e, st);
    }

    final database = AppDatabase(appDirs.dbPath);

    final settingsService = await SettingsService.create();

    final audioService = AudioService();

    final queueService = QueueService();

    final playbackService = PlaybackService(
      audioService: audioService,
      queueService: queueService,
      database: database,
      settingsService: settingsService,
    );
    await playbackService.restoreState();

    final libraryService = LibraryService(database: database);

    final scannerService = ScannerService(
      database: database,
      appDirs: appDirs,
      settingsService: settingsService,
    );

    final lrclibService = LrclibService(appDirs.lyricsDbPath);

    return DI._(
      appDirs: appDirs,
      database: database,
      settingsService: settingsService,
      audioService: audioService,
      playbackService: playbackService,
      queueService: queueService,
      libraryService: libraryService,
      scannerService: scannerService,
      lrclibService: lrclibService,
    );
  }

  /// Provider list for [MultiProvider].
  List<SingleChildWidget> get providers => [
        ChangeNotifierProvider<SettingsService>.value(value: settingsService),
        ChangeNotifierProvider<PlaybackService>.value(value: playbackService),
        ChangeNotifierProvider<QueueService>.value(value: queueService),
        Provider<LibraryService>.value(value: libraryService),
        ChangeNotifierProvider<ScannerService>.value(value: scannerService),
        Provider<AudioService>.value(value: audioService),
        Provider<AppDatabase>.value(value: database),
        Provider<LrclibService>.value(value: lrclibService),
      ];
}
