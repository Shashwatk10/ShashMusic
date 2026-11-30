// SPDX-License-Identifier: GPL-3.0-only
// Copyright 2026 Shashwat Kushwaha

import 'dart:async';
import 'dart:io';
import 'dart:isolate';

import 'package:flutter/foundation.dart';
import 'package:flutter_taglib/flutter_taglib.dart';
import 'package:path/path.dart' as p;

import 'package:shash_music/core/constants.dart';
import 'package:shash_music/data/database.dart';
import 'package:shash_music/services/app_dirs.dart';
import 'package:shash_music/services/settings_service.dart';

/// Scans user‑configured library folders for audio files, reads tags, extracts
/// cover art, and upserts metadata into the database.
///
/// Heavy work runs in an isolate so the UI stays responsive.
class ScannerService {
  ScannerService({
    required AppDatabase database,
    required AppDirs appDirs,
    required SettingsService settingsService,
  })  : _db = database,
        _appDirs = appDirs,
        _settings = settingsService;

  final AppDatabase _db;
  final AppDirs _appDirs;
  final SettingsService _settings;

  final _progressController = StreamController<ScanProgress>.broadcast();

  /// Stream of scan progress updates.
  Stream<ScanProgress> get progress => _progressController.stream;

  bool _scanning = false;
  bool get isScanning => _scanning;

  /// Starts a full library scan. No‑op if a scan is already in progress.
  Future<void> scan() async {
    if (_scanning) return;
    _scanning = true;

    final folders = _settings.libraryFolders;
    if (folders.isEmpty) {
      _scanning = false;
      return;
    }

    try {
      // Collect audio file paths.
      final files = await _collectAudioFiles(folders);
      final total = files.length;

      for (var i = 0; i < total; i++) {
        final filePath = files[i];
        _progressController.add(ScanProgress(
          scanned: i,
          total: total,
          currentFile: filePath,
        ));

        try {
          await _processFile(filePath);
        } catch (e) {
          // Skip corrupt / unreadable files.
          debugPrint('Scanner: skipping $filePath – $e');
        }
      }

      _progressController.add(ScanProgress(
        scanned: total,
        total: total,
        currentFile: '',
      ));
    } finally {
      _scanning = false;
    }
  }

  // ── Internals ─────────────────────────────────────────────────────────

  /// Walks [folders] and returns every file whose extension is in
  /// [AppConstants.supportedAudioExtensions].
  Future<List<String>> _collectAudioFiles(List<String> folders) async {
    return Isolate.run(() {
      final results = <String>[];
      final exts = AppConstants.supportedAudioExtensions
          .map((e) => '.$e')
          .toSet();

      for (final folder in folders) {
        final dir = Directory(folder);
        if (!dir.existsSync()) continue;

        for (final entity in dir.listSync(recursive: true)) {
          if (entity is File) {
            final ext = p.extension(entity.path).toLowerCase();
            if (exts.contains(ext)) {
              results.add(entity.path);
            }
          }
        }
      }
      return results;
    });
  }

  /// Reads tags from [filePath], extracts cover art, and upserts the track
  /// into the database.
  Future<void> _processFile(String filePath) async {
    final tag = await FlutterTaglib.getMetadata(path: filePath);
    if (tag == null) return;

    // Extract cover art when available.
    String? coverPath;
    final artwork = await FlutterTaglib.getArtwork(path: filePath);
    if (artwork != null && artwork.isNotEmpty) {
      final hash = filePath.hashCode.toRadixString(16);
      coverPath = p.join(_appDirs.coversDir, '$hash.jpg');
      final coverFile = File(coverPath);
      if (!coverFile.existsSync()) {
        await coverFile.writeAsBytes(artwork);
      }
    }

    await _db.upsertTrack(
      filePath: filePath,
      title: tag.title ?? p.basenameWithoutExtension(filePath),
      artist: tag.artist ?? 'Unknown Artist',
      album: tag.album ?? 'Unknown Album',
      albumArtist: tag.albumArtist,
      genre: tag.genre,
      trackNumber: tag.trackNumber,
      year: tag.year,
      duration: tag.duration ?? 0,
      coverPath: coverPath,
    );
  }

  void dispose() {
    _progressController.close();
  }
}

/// Progress snapshot emitted during a library scan.
class ScanProgress {
  const ScanProgress({
    required this.scanned,
    required this.total,
    required this.currentFile,
  });

  final int scanned;
  final int total;
  final String currentFile;

  double get fraction => total == 0 ? 0 : scanned / total;
}
