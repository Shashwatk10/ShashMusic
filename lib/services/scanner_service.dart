// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Shashwat Kushwaha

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
import 'package:shash_music/services/app_logger.dart';
import 'package:shash_music/services/settings_service.dart';

/// Scans user-configured library folders for audio files off the UI thread,
/// processes them in small batches, writes cover art immediately, and upserts
/// metadata into SQLite on the main isolate.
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

  static const int _batchSize = 32;

  final _progressController = StreamController<ScanProgress>.broadcast();
  Stream<ScanProgress> get progress => _progressController.stream;

  bool _scanning = false;
  bool get isScanning => _scanning;

  /// Starts a full library scan. No-op if a scan is already in progress.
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
      AppLogger.log('scan: collecting audio files from $folders');
      final existing = _db.getExistingTrackSignatures();
      final collected = await _collectAudioFiles(folders, existing);
      final files = collected.filesToScan;
      final total = files.length;
      AppLogger.log(
          'scan: found ${collected.presentPathsLower.length} audio files ($total new/modified)');

      final coversDir = _appDirs.coversDir;
      final logPath = _appDirs.logFile;

      for (var start = 0; start < total; start += _batchSize) {
        final end = (start + _batchSize).clamp(0, total);
        final batch = files.sublist(start, end);

        _progressController.add(ScanProgress(
          scanned: start,
          total: total,
          currentFile: batch.first,
        ));

        final records = await _runBatch(batch, coversDir, logPath);

        if (records.isNotEmpty) {
          AppLogger.log('scan: writing batch [$start..$end] (${records.length} tracks) to DB');
          _db.transaction(() {
            for (final r in records) {
              _db.upsertArtist(name: r.artist);
              _db.upsertAlbum(
                title: r.album,
                artist: r.artist,
                year: r.year,
                coverPath: r.coverPath,
              );
              _db.upsertTrack(
                filePath: r.filePath,
                fileSize: r.fileSize,
                title: r.title,
                artist: r.artist,
                album: r.album,
                genre: r.genre,
                trackNumber: r.trackNumber,
                year: r.year,
                duration: Duration(milliseconds: r.durationMs),
                bitrate: r.bitrate,
                sampleRate: r.sampleRate,
                channels: r.channels,
                codec: r.codec,
                coverPath: r.coverPath,
                dateAdded: DateTime.fromMillisecondsSinceEpoch(r.createdMs),
                dateModified: DateTime.fromMillisecondsSinceEpoch(r.modifiedMs),
              );
            }
          });
        }

        // Yield to UI event loop between batches.
        await Future<void>.delayed(Duration.zero);
      }

      _db.cleanupAfterScan(
        presentPathsLower: collected.presentPathsLower,
        unmountedFolders: collected.unmountedFolders,
      );

      _progressController.add(ScanProgress(
        scanned: total,
        total: total,
        currentFile: '',
      ));
      AppLogger.log('scan: finished ($total files scanned)');
    } catch (e, st) {
      AppLogger.log('scan: fatal error', e, st);
    } finally {
      _scanning = false;
      notifyListeners();
    }
  }

  /// Re-reads tags and cover art for a single [filePath] and updates the DB.
  Future<void> refreshFile(String filePath) async {
    final coversDir = _appDirs.coversDir;
    final logPath = _appDirs.logFile;
    final records = await _runBatch([filePath], coversDir, logPath);
    if (records.isEmpty) return;
    final r = records.first;
    _db.transaction(() {
      _db.upsertArtist(name: r.artist);
      _db.upsertAlbum(
        title: r.album,
        artist: r.artist,
        year: r.year,
        coverPath: r.coverPath,
      );
      _db.upsertTrack(
        filePath: r.filePath,
        fileSize: r.fileSize,
        title: r.title,
        artist: r.artist,
        album: r.album,
        genre: r.genre,
        trackNumber: r.trackNumber,
        year: r.year,
        duration: Duration(milliseconds: r.durationMs),
        bitrate: r.bitrate,
        sampleRate: r.sampleRate,
        channels: r.channels,
        codec: r.codec,
        coverPath: r.coverPath,
        dateAdded: DateTime.fromMillisecondsSinceEpoch(r.createdMs),
        dateModified: DateTime.fromMillisecondsSinceEpoch(r.modifiedMs),
      );
    });
    notifyListeners();
  }

  /// Reads metadata for a single file without requiring it to be in a library
  /// folder, returning a [Track] ready for immediate playback.
  Future<Track?> readTrackMetadata(String filePath) async {
    final coversDir = _appDirs.coversDir;
    final logPath = _appDirs.logFile;
    final records = await _runBatch([filePath], coversDir, logPath);
    if (records.isEmpty) return null;
    final r = records.first;
    return Track(
      id: 0,
      title: r.title,
      artist: r.artist,
      album: r.album == 'Unknown Album' ? null : r.album,
      genre: r.genre,
      year: r.year,
      trackNumber: r.trackNumber,
      duration: Duration(milliseconds: r.durationMs),
      filePath: r.filePath,
      fileSize: r.fileSize,
      bitrate: r.bitrate,
      sampleRate: r.sampleRate,
      channels: r.channels,
      codec: r.codec,
      coverPath: r.coverPath,
      dateAdded: DateTime.fromMillisecondsSinceEpoch(r.createdMs),
      dateModified: DateTime.fromMillisecondsSinceEpoch(r.modifiedMs),
    );
  }

  static Future<List<_ScannedTrackRecord>> _runBatch(
    List<String> batch,
    String coversDir,
    String logPath,
  ) {
    return Isolate.run(() => _scanBatchInIsolate(batch, coversDir, logPath));
  }

  Future<
      ({
        List<String> filesToScan,
        Set<String> presentPathsLower,
        List<String> unmountedFolders,
      })> _collectAudioFiles(
    List<String> folders,
    Map<String, ({int fileSize, int modifiedMs, String? coverPath})> existing,
  ) {
    final foldersCopy = List<String>.from(folders);
    final existingCopy =
        Map<String, ({int fileSize, int modifiedMs, String? coverPath})>.from(
            existing);
    final exts =
        AppConstants.supportedAudioExtensions.map((e) => '.$e').toSet();
    return Isolate.run(
      () => _collectAudioFilesInIsolate(foldersCopy, existingCopy, exts),
    );
  }

  @override
  void dispose() {
    _progressController.close();
    super.dispose();
  }
}

/// Top-level isolate worker: reads tags & writes cover art to disk one file
/// at a time so artwork bytes are never accumulated in memory.
List<_ScannedTrackRecord> _scanBatchInIsolate(
  List<String> filePaths,
  String coversDir,
  String logPath,
) {
  final logFile = File(logPath);
  void logLine(String msg) {
    try {
      logFile.writeAsStringSync(
        '[${DateTime.now().toIso8601String()}] $msg\n',
        mode: FileMode.append,
        flush: true,
      );
    } catch (_) {}
  }

  final out = <_ScannedTrackRecord>[];
  for (final filePath in filePaths) {
    try {
      final file = File(filePath);
      if (!file.existsSync()) continue;
      final stat = file.statSync();
      if (stat.size == 0) continue;

      logLine('scanWorker: opening $filePath');
      final tag = TagLibFile.open(
        filePath,
        audioPropertiesStyle: TagLibAudioPropertiesStyle.fast,
      );
      if (tag == null) {
        logLine('scanWorker: TagLibFile.open returned null for $filePath');
        continue;
      }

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

        String? coverPath;
        final artwork = tag.coverData;
        if (artwork != null && artwork.isNotEmpty) {
          final hash = '$album|$artist'.hashCode.toRadixString(16);
          coverPath = p.join(coversDir, '$hash.jpg');
          final coverFile = File(coverPath);
          if (!coverFile.existsSync()) {
            coverFile.writeAsBytesSync(artwork);
          }
        }

        out.add(_ScannedTrackRecord(
          filePath: filePath,
          fileSize: stat.size,
          createdMs: stat.changed.millisecondsSinceEpoch,
          modifiedMs: stat.modified.millisecondsSinceEpoch,
          title: title,
          artist: artist,
          album: album,
          genre: rawGenre.isNotEmpty ? rawGenre : null,
          trackNumber: tag.track > 0 ? tag.track : null,
          year: tag.year > 0 ? tag.year : null,
          durationMs: tag.duration.inMilliseconds,
          bitrate: tag.bitrate > 0 ? tag.bitrate : null,
          sampleRate: tag.sampleRate > 0 ? tag.sampleRate : null,
          channels: tag.channels > 0 ? tag.channels : null,
          codec: tag.format,
          coverPath: coverPath,
        ));
      } finally {
        tag.close();
      }
    } catch (e) {
      logLine('scanWorker: skipping $filePath ($e)');
    }
  }
  return out;
}

class _ScannedTrackRecord {
  const _ScannedTrackRecord({
    required this.filePath,
    required this.fileSize,
    required this.createdMs,
    required this.modifiedMs,
    required this.title,
    required this.artist,
    required this.album,
    this.genre,
    this.trackNumber,
    this.year,
    required this.durationMs,
    this.bitrate,
    this.sampleRate,
    this.channels,
    this.codec,
    this.coverPath,
  });

  final String filePath;
  final int fileSize;
  final int createdMs;
  final int modifiedMs;
  final String title;
  final String artist;
  final String album;
  final String? genre;
  final int? trackNumber;
  final int? year;
  final int durationMs;
  final int? bitrate;
  final int? sampleRate;
  final int? channels;
  final String? codec;
  final String? coverPath;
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

/// Collects audio files to scan off the UI isolate using plain arguments only.
({
  List<String> filesToScan,
  Set<String> presentPathsLower,
  List<String> unmountedFolders,
}) _collectAudioFilesInIsolate(
  List<String> folders,
  Map<String, ({int fileSize, int modifiedMs, String? coverPath})> existing,
  Set<String> exts,
) {
  final filesToScan = <String>[];
  final presentPathsLower = <String>{};
  final unmountedFolders = <String>[];

  for (final folder in folders) {
    final dir = Directory(folder);
    if (!dir.existsSync()) {
      unmountedFolders.add(folder);
      continue;
    }

    try {
      for (final entity in dir.listSync(recursive: true)) {
        if (entity is! File) continue;
        final ext = p.extension(entity.path).toLowerCase();
        if (!exts.contains(ext)) continue;

        final normLower = p.normalize(entity.path).toLowerCase();
        if (!presentPathsLower.add(normLower)) continue;

        final sig = existing[normLower];
        if (sig != null) {
          try {
            final stat = entity.statSync();
            final coverOk =
                sig.coverPath == null || File(sig.coverPath!).existsSync();
            if (stat.size == sig.fileSize &&
                stat.modified.millisecondsSinceEpoch == sig.modifiedMs &&
                coverOk) {
              continue;
            }
          } catch (_) {}
        }
        filesToScan.add(entity.path);
      }
    } catch (_) {
      // Ignore unreadable directory entries so other folders still scan.
    }
  }
  return (
    filesToScan: filesToScan,
    presentPathsLower: presentPathsLower,
    unmountedFolders: unmountedFolders,
  );
}
