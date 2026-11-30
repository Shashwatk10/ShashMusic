// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Shashwat Kushwaha

import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';

import 'package:shash_music/data/database.dart';
import 'package:shash_music/services/app_dirs.dart';
import 'package:shash_music/services/app_logger.dart';
import 'package:shash_music/services/scanner_service.dart';
import 'package:shash_music/services/settings_service.dart';

/// Builds a minimal valid FLAC file (fLaC + STREAMINFO + VORBIS_COMMENT + PICTURE)
/// so TagLib / scanner can be stress-tested without touching user music.
Uint8List _buildMinimalFlac({
  required String title,
  required String artist,
  required String album,
  Uint8List? artwork,
}) {
  final out = BytesBuilder();
  // Magic: fLaC
  out.add([0x66, 0x4C, 0x61, 0x43]);
  // STREAMINFO (type 0, length 34, not last)
  out.add([0x00, 0x00, 0x00, 0x22]);
  final streamInfo = Uint8List(34);
  // min/max blocksize = 4096
  streamInfo[0] = 0x10;
  streamInfo[2] = 0x10;
  // sample rate 44100 (0x0AC44) << 12 | 2ch (1<<9) | 16bps (15<<4)
  streamInfo[10] = 0x0A;
  streamInfo[11] = 0xC4;
  streamInfo[12] = 0x42;
  streamInfo[13] = 0xF0;
  out.add(streamInfo);

  // VORBIS_COMMENT (type 4)
  final comments = [
    'TITLE=$title',
    'ARTIST=$artist',
    'ALBUM=$album',
  ];
  final vc = BytesBuilder();
  const vendor = 'ShashTest';
  vc.add(_u32le(vendor.length));
  vc.add(vendor.codeUnits);
  vc.add(_u32le(comments.length));
  for (final c in comments) {
    final bytes = c.codeUnits;
    vc.add(_u32le(bytes.length));
    vc.add(bytes);
  }
  final vcBytes = vc.toBytes();
  final hasPic = artwork != null && artwork.isNotEmpty;
  out.add([
    hasPic ? 0x04 : 0x84,
    (vcBytes.length >> 16) & 0xFF,
    (vcBytes.length >> 8) & 0xFF,
    vcBytes.length & 0xFF,
  ]);
  out.add(vcBytes);

  if (hasPic) {
    final pic = BytesBuilder();
    pic.add(_u32be(3)); // Front cover
    const mime = 'image/jpeg';
    pic.add(_u32be(mime.length));
    pic.add(mime.codeUnits);
    pic.add(_u32be(0)); // description
    pic.add(_u32be(1)); // width
    pic.add(_u32be(1)); // height
    pic.add(_u32be(24)); // depth
    pic.add(_u32be(0)); // colors
    pic.add(_u32be(artwork.length));
    pic.add(artwork);
    final picBytes = pic.toBytes();
    out.add([
      0x86, // last block + PICTURE (type 6)
      (picBytes.length >> 16) & 0xFF,
      (picBytes.length >> 8) & 0xFF,
      picBytes.length & 0xFF,
    ]);
    out.add(picBytes);
  }
  return out.toBytes();
}

List<int> _u32le(int v) =>
    [v & 0xFF, (v >> 8) & 0xFF, (v >> 16) & 0xFF, (v >> 24) & 0xFF];

List<int> _u32be(int v) =>
    [(v >> 24) & 0xFF, (v >> 16) & 0xFF, (v >> 8) & 0xFF, v & 0xFF];

void main() {
  test('ScannerService scans 1000 generated FLAC files + Hindi + corrupt file without crashing',
      () async {
    SharedPreferences.setMockInitialValues({});
    final tmpRoot = await Directory.systemTemp.createTemp('shash_scan_test_');
    addTearDown(() async {
      if (tmpRoot.existsSync()) {
        await tmpRoot.delete(recursive: true);
      }
    });

    final musicDir = Directory(p.join(tmpRoot.path, 'music'))..createSync();
    final dataDir = Directory(p.join(tmpRoot.path, 'data'))..createSync();
    final coversDir = Directory(p.join(dataDir.path, 'covers'))..createSync();

    // Large fake artwork payload (64 KB)
    final bigArt = Uint8List.fromList(List.filled(65536, 0xAB));
    final sampleFlac = _buildMinimalFlac(
      title: 'Test Track',
      artist: 'Test Artist',
      album: 'Test Album',
      artwork: bigArt,
    );

    // 998 standard FLACs + 2 Hindi-named FLACs + 1 corrupt FLAC = 1001 files
    for (var i = 0; i < 998; i++) {
      File(p.join(musicDir.path, 'track_$i.flac')).writeAsBytesSync(sampleFlac);
    }
    File(p.join(musicDir.path, 'तुम_ही_हो_1.flac')).writeAsBytesSync(sampleFlac);
    File(p.join(musicDir.path, 'केसरिया_2.flac')).writeAsBytesSync(sampleFlac);
    File(p.join(musicDir.path, 'corrupt.flac'))
        .writeAsBytesSync([0x00, 0xFF, 0x13, 0x37]);

    final db = AppDatabase(p.join(dataDir.path, 'library.db'));
    addTearDown(db.dispose);

    final settings = await SettingsService.create();
    settings.addLibraryFolder(musicDir.path);

    final appDirs = AppDirs()..root = dataDir.path;
    AppLogger.initialize(appDirs.logFile);
    final scanner = ScannerService(
      database: db,
      appDirs: appDirs,
      settingsService: settings,
    );
    addTearDown(scanner.dispose);

    await scanner.scan();

    final tracks = db.getAllTracks();
    if (tracks.isEmpty && File(appDirs.logFile).existsSync()) {
      // ignore: avoid_print
      print(File(appDirs.logFile).readAsStringSync().split('\n').take(5).join('\n'));
    }
    // Corrupt file may be skipped or opened with fallback; either way >= 1000 valid tracks
    expect(tracks.length, greaterThanOrEqualTo(1000));
    expect(coversDir.listSync(), isNotEmpty);
  });
}
