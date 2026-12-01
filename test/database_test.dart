// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Shashwat Kushwaha

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart' as sq;
import 'package:shash_music/data/database.dart';

void main() {
  late AppDatabase db;

  setUp(() {
    db = AppDatabase(':memory:');
  });

  tearDown(() {
    db.dispose();
  });

  test('upserts and queries tracks, albums, artists, and search', () {
    db.upsertArtist(name: 'Arijit Singh');
    db.upsertAlbum(title: 'Tum Hi Ho', artist: 'Arijit Singh', year: 2013);
    db.upsertTrack(
      title: 'Tum Hi Ho',
      artist: 'Arijit Singh',
      album: 'Tum Hi Ho',
      genre: 'Bollywood',
      year: 2013,
      trackNumber: 1,
      duration: const Duration(minutes: 4, seconds: 22),
      filePath: r'C:\Music\tum_hi_ho.flac',
      fileSize: 30000000,
      bitrate: 1096,
      sampleRate: 44100,
      channels: 2,
      codec: 'FLAC',
      dateAdded: DateTime(2026, 1, 1),
      dateModified: DateTime(2026, 1, 1),
    );

    final tracks = db.getAllTracks();
    expect(tracks, hasLength(1));
    expect(tracks.first.title, 'Tum Hi Ho');

    final albums = db.getAllAlbums();
    expect(albums, hasLength(1));
    expect(albums.first.trackCount, 1);

    final artists = db.getAllArtists();
    expect(artists, hasLength(1));
    expect(artists.first.trackCount, 1);

    expect(db.searchTracks('Arijit'), hasLength(1));
    expect(db.searchTracks('nonexistent'), isEmpty);
  });

  test('built-in playlists and history work', () {
    final playlists = db.getPlaylists();
    expect(playlists.map((p) => p.id), containsAll(['liked', 'history']));

    final trackId = db.upsertTrack(
      title: 'Test',
      artist: 'Artist',
      duration: const Duration(seconds: 120),
      filePath: r'C:\Music\test.mp3',
      fileSize: 1024,
      dateAdded: DateTime(2026, 1, 1),
      dateModified: DateTime(2026, 1, 1),
    );

    db.addTrackToPlaylist('liked', trackId);
    expect(db.getPlaylistTracks('liked'), hasLength(1));
    db.removeTrackFromPlaylist('liked', trackId);
    expect(db.getPlaylistTracks('liked'), isEmpty);

    db.addToHistory(trackId);
    expect(db.getHistory(), hasLength(1));
  });

  test('migrates v1 date_added from disk creation time and preserves playlists', () {
    final tempDir = Directory.systemTemp.createTempSync('shash_db_mig_');
    addTearDown(() => tempDir.deleteSync(recursive: true));

    final dbPath = p.join(tempDir.path, 'library.db');
    final songFile = File(p.join(tempDir.path, 'song.flac'))
      ..writeAsBytesSync([1, 2, 3, 4]);
    final expectedCreatedMs = songFile.statSync().changed.millisecondsSinceEpoch;

    // Create a v1 database (user_version = 0) with a stale date_added and a playlist.
    final raw = sq.sqlite3.open(dbPath);
    raw.execute('''
      CREATE TABLE tracks (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        title TEXT NOT NULL, artist TEXT NOT NULL, album_artist TEXT,
        album TEXT, genre TEXT, year INTEGER, track_number INTEGER,
        disc_number INTEGER, duration_ms INTEGER NOT NULL,
        file_path TEXT NOT NULL UNIQUE, file_size INTEGER NOT NULL,
        bitrate INTEGER, sample_rate INTEGER, channels INTEGER, codec TEXT,
        cover_path TEXT, lyrics TEXT,
        date_added INTEGER NOT NULL, date_modified INTEGER NOT NULL
      )
    ''');
    raw.execute('''
      CREATE TABLE albums (id INTEGER PRIMARY KEY AUTOINCREMENT, title TEXT NOT NULL, artist TEXT, year INTEGER, cover_path TEXT, UNIQUE(title, artist))
    ''');
    raw.execute('''
      CREATE TABLE artists (id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL UNIQUE, image_path TEXT)
    ''');
    raw.execute('''
      CREATE TABLE playlists (id TEXT PRIMARY KEY, name TEXT NOT NULL, created_at INTEGER NOT NULL, is_built_in INTEGER NOT NULL DEFAULT 0)
    ''');
    raw.execute('''
      CREATE TABLE playlist_tracks (playlist_id TEXT NOT NULL, track_id INTEGER NOT NULL, position INTEGER NOT NULL, PRIMARY KEY (playlist_id, track_id))
    ''');
    raw.execute('''
      CREATE TABLE play_history (id INTEGER PRIMARY KEY AUTOINCREMENT, track_id INTEGER NOT NULL, played_at INTEGER NOT NULL)
    ''');
    raw.execute(
      'INSERT INTO tracks (title, artist, duration_ms, file_path, file_size, date_added, date_modified) VALUES (?, ?, ?, ?, ?, ?, ?)',
      ['Song', 'Artist', 1000, songFile.path, 4, 12345, 12345],
    );
    raw.execute(
      'INSERT INTO playlists (id, name, created_at, is_built_in) VALUES (?, ?, ?, 0)',
      ['custom1', 'Favorites', 1000],
    );
    raw.execute(
      'INSERT INTO playlist_tracks (playlist_id, track_id, position) VALUES (?, ?, ?)',
      ['custom1', 1, 0],
    );
    raw.dispose();

    final migrated = AppDatabase(dbPath);
    addTearDown(migrated.dispose);
    final tracks = migrated.getAllTracks();
    expect(tracks, hasLength(1));
    expect(tracks.first.dateAdded.millisecondsSinceEpoch, expectedCreatedMs);
    expect(migrated.getPlaylistTracks('custom1'), hasLength(1));
  });

  test('cleanupAfterScan removes deleted tracks and orphans but keeps unmounted', () {
    db.upsertArtist(name: 'GoneArtist');
    db.upsertAlbum(title: 'GoneAlbum', artist: 'GoneArtist');
    db.upsertTrack(
      title: 'Gone',
      artist: 'GoneArtist',
      album: 'GoneAlbum',
      duration: const Duration(seconds: 10),
      filePath: r'C:\Music\gone.flac',
      fileSize: 100,
      dateAdded: DateTime(2026, 1, 1),
      dateModified: DateTime(2026, 1, 1),
    );
    db.upsertArtist(name: 'DriveArtist');
    db.upsertAlbum(title: 'DriveAlbum', artist: 'DriveArtist');
    db.upsertTrack(
      title: 'Unmounted',
      artist: 'DriveArtist',
      album: 'DriveAlbum',
      duration: const Duration(seconds: 10),
      filePath: r'Z:\OfflineMusic\track.flac',
      fileSize: 100,
      dateAdded: DateTime(2026, 1, 1),
      dateModified: DateTime(2026, 1, 1),
    );

    db.cleanupAfterScan(
      presentPathsLower: <String>{},
      unmountedFolders: [r'Z:\OfflineMusic'],
    );

    final remaining = db.getAllTracks();
    expect(remaining, hasLength(1));
    expect(remaining.first.title, 'Unmounted');
    expect(db.getAllArtists().map((a) => a.name), ['DriveArtist']);
    expect(db.getAllAlbums().map((a) => a.title), ['DriveAlbum']);
  });
}
