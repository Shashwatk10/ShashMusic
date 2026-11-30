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
import 'package:shash_music/data/models/track.dart';
import 'package:shash_music/services/app_dirs.dart';
import 'package:shash_music/services/settings_service.dart';

/// Scans user‑configured library folders for audio files, reads tags, extracts
/// cover art, and upserts metadata into the database.
///
/// Heavy work runs in an isolate so the UI stays responsive.
class ScannerService extends ChangeNotifier {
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
    notifyListeners();

    final folders = _settings.libraryFolders;
    if (folders.isEmpty) {
      _scanning = false;
      notifyListeners();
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
      notifyListeners();
    }
  }

  /// Re-reads tags and cover art for a single [filePath] and updates the DB.
  Future<void> refreshFile(String filePath) async {
    await _processFile(filePath);
    notifyListeners();
  }

  /// Reads metadata for a single file without requiring it to be in a library
  /// folder, returning a [Track] ready for immediate playback.
  Future<Track?> readTrackMetadata(String filePath) async {
    final file = File(filePath);
    if (!file.existsSync()) return null;
    final stat = file.statSync();
    final tag = TagLibFile.open(filePath);
    if (tag == null) {
      return Track(
        id: 0,
        title: p.basenameWithoutExtension(filePath),
        artist: 'Unknown Artist',
        duration: Duration.zero,
        filePath: filePath,
        fileSize: stat.size,
        dateAdded: DateTime.now(),
        dateModified: stat.modified,
      );
    }
    try {
      final rawTitle = tag.title.trim();
      final rawArtist = tag.artist.trim();
      final rawAlbum = tag.album.trim();
      final rawGenre = tag.genre.trim();
      String? coverPath;
      final artwork = tag.coverData;
      if (artwork != null && artwork.isNotEmpty) {
        final hash = '${rawAlbum}_$rawArtist'.hashCode.toRadixString(16);
        coverPath = p.join(_appDirs.coversDir, '$hash.jpg');
        final coverFile = File(coverPath);
        if (!coverFile.existsSync()) {
          await coverFile.writeAsBytes(artwork);
        }
      }
      return Track(
        id: 0,
        title: rawTitle.isNotEmpty
            ? rawTitle
            : p.basenameWithoutExtension(filePath),
        artist: rawArtist.isNotEmpty ? rawArtist : 'Unknown Artist',
        album: rawAlbum.isNotEmpty ? rawAlbum : null,
        genre: rawGenre.isNotEmpty ? rawGenre : null,
        year: tag.year > 0 ? tag.year : null,
        trackNumber: tag.track > 0 ? tag.track : null,
        duration: tag.duration,
        filePath: filePath,
        fileSize: stat.size,
        bitrate: tag.bitrate > 0 ? tag.bitrate : null,
        sampleRate: tag.sampleRate > 0 ? tag.sampleRate : null,
        channels: tag.channels > 0 ? tag.channels : null,
        codec: tag.format,
        coverPath: coverPath,
        dateAdded: DateTime.now(),
        dateModified: stat.modified,
      );
    } finally {
      tag.close();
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
    final file = File(filePath);
    if (!file.existsSync()) return;
    final stat = file.statSync();

    final tag = TagLibFile.open(filePath);
    if (tag == null) return;

    try {
      final rawTitle = tag.title.trim();
      final rawArtist = tag.artist.trim();
      final rawAlbum = tag.album.trim();
      final rawGenre = tag.genre.trim();

      final title = rawTitle.isNotEmpty
          ? rawTitle
          : p.basenameWithoutExtension(filePath);
      final artist = rawArtist.isNotEmpty ? rawArtist : 'Unknown Artist';
      final album = rawAlbum.isNotEmpty ? rawAlbum : 'Unknown Album';

      // Extract cover art when available.
      String? coverPath;
      final artwork = tag.coverData;
      if (artwork != null && artwork.isNotEmpty) {
        final hash = '$album|$artist'.hashCode.toRadixString(16);
        coverPath = p.join(_appDirs.coversDir, '$hash.jpg');
        final coverFile = File(coverPath);
        if (!coverFile.existsSync()) {
          await coverFile.writeAsBytes(artwork);
        }
      }

      _db.transaction(() {
        _db.upsertArtist(name: artist);
        _db.upsertAlbum(
          title: album,
          artist: artist,
          year: tag.year > 0 ? tag.year : null,
          coverPath: coverPath,
        );
        _db.upsertTrack(
          filePath: filePath,
          fileSize: stat.size,
          title: title,
          artist: artist,
          album: album,
          genre: rawGenre.isNotEmpty ? rawGenre : null,
          trackNumber: tag.track > 0 ? tag.track : null,
          year: tag.year > 0 ? tag.year : null,
          duration: tag.duration,
          bitrate: tag.bitrate > 0 ? tag.bitrate : null,
          sampleRate: tag.sampleRate > 0 ? tag.sampleRate : null,
          channels: tag.channels > 0 ? tag.channels : null,
          codec: tag.format,
          coverPath: coverPath,
          dateAdded: DateTime.now(),
          dateModified: stat.modified,
        );
      });
    } finally {
      tag.close();
    }
  }

  @override
  void dispose() {
    _progressController.close();
    super.dispose();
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
