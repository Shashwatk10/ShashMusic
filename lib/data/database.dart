// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Shashwat Kushwaha

import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart';
import 'package:shash_music/data/models/track.dart';
import 'package:shash_music/data/models/album.dart';
import 'package:shash_music/data/models/artist.dart';
import 'package:shash_music/data/models/playlist.dart';

/// SQLite-backed database for the music library.
class AppDatabase {
  final Database _db;
  final String dbPath;

  AppDatabase(this.dbPath) : _db = sqlite3.open(dbPath) {
    _db.execute('PRAGMA busy_timeout = 2000');
    try {
      _db.execute('PRAGMA journal_mode = WAL');
    } catch (_) {
      // Fall back to default journal mode if WAL lock is held by another process.
    }
    _db.execute('PRAGMA foreign_keys = ON');
    _createTables();
    _ensureBuiltInPlaylists();
    _migrate();
  }

  /// Opens a read-only handle for off-UI-isolate queries (no DDL/migrations).
  AppDatabase.readOnly(this.dbPath)
      : _db = sqlite3.open(dbPath, mode: OpenMode.readOnly) {
    _db.execute('PRAGMA busy_timeout = 2000');
  }

  // ---------------------------------------------------------------------------
  // Schema
  // ---------------------------------------------------------------------------

  void _createTables() {
    _db.execute('''
      CREATE TABLE IF NOT EXISTS tracks (
        id            INTEGER PRIMARY KEY AUTOINCREMENT,
        title         TEXT    NOT NULL,
        artist        TEXT    NOT NULL,
        album_artist  TEXT,
        album         TEXT,
        genre         TEXT,
        year          INTEGER,
        track_number  INTEGER,
        disc_number   INTEGER,
        duration_ms   INTEGER NOT NULL,
        file_path     TEXT    NOT NULL UNIQUE,
        file_size     INTEGER NOT NULL,
        bitrate       INTEGER,
        sample_rate   INTEGER,
        channels      INTEGER,
        codec         TEXT,
        cover_path    TEXT,
        lyrics        TEXT,
        date_added    INTEGER NOT NULL,
        date_modified INTEGER NOT NULL
      )
    ''');

    _db.execute('''
      CREATE TABLE IF NOT EXISTS albums (
        id         INTEGER PRIMARY KEY AUTOINCREMENT,
        title      TEXT NOT NULL,
        artist     TEXT,
        year       INTEGER,
        cover_path TEXT,
        UNIQUE(title, artist)
      )
    ''');

    _db.execute('''
      CREATE TABLE IF NOT EXISTS artists (
        id         INTEGER PRIMARY KEY AUTOINCREMENT,
        name       TEXT NOT NULL UNIQUE,
        image_path TEXT
      )
    ''');

    _db.execute('''
      CREATE TABLE IF NOT EXISTS playlists (
        id         TEXT    PRIMARY KEY,
        name       TEXT    NOT NULL,
        created_at INTEGER NOT NULL,
        is_built_in INTEGER NOT NULL DEFAULT 0
      )
    ''');

    _db.execute('''
      CREATE TABLE IF NOT EXISTS playlist_tracks (
        playlist_id TEXT    NOT NULL REFERENCES playlists(id) ON DELETE CASCADE,
        track_id    INTEGER NOT NULL REFERENCES tracks(id) ON DELETE CASCADE,
        position    INTEGER NOT NULL,
        PRIMARY KEY (playlist_id, track_id)
      )
    ''');

    _db.execute('''
      CREATE TABLE IF NOT EXISTS play_history (
        id        INTEGER PRIMARY KEY AUTOINCREMENT,
        track_id  INTEGER NOT NULL REFERENCES tracks(id) ON DELETE CASCADE,
        played_at INTEGER NOT NULL
      )
    ''');

    // Indexes
    _db.execute(
        'CREATE INDEX IF NOT EXISTS idx_tracks_artist ON tracks(artist)');
    _db.execute('CREATE INDEX IF NOT EXISTS idx_tracks_album ON tracks(album)');
    _db.execute(
        'CREATE INDEX IF NOT EXISTS idx_tracks_file_path ON tracks(file_path)');
    _db.execute(
        'CREATE INDEX IF NOT EXISTS idx_play_history_played ON play_history(played_at DESC)');
    _db.execute(
        'CREATE INDEX IF NOT EXISTS idx_playlist_tracks_pid ON playlist_tracks(playlist_id)');
  }

  void _ensureBuiltInPlaylists() {
    final now = DateTime.now().millisecondsSinceEpoch;
    _db.execute(
      'INSERT OR IGNORE INTO playlists (id, name, created_at, is_built_in) VALUES (?, ?, ?, 1)',
      [Playlist.likedId, 'Liked', now],
    );
    _db.execute(
      'INSERT OR IGNORE INTO playlists (id, name, created_at, is_built_in) VALUES (?, ?, ?, 1)',
      [Playlist.historyId, 'History', now],
    );
  }

  void _migrate() {
    final version =
        _db.select('PRAGMA user_version').first['user_version'] as int;
    if (version < 2) {
      // Backfill date_added from each file's disk creation time without
      // touching playlists, play history, or custom user data.
      final rows = _db.select('SELECT id, file_path FROM tracks');
      if (rows.isNotEmpty) {
        transaction(() {
          final stmt =
              _db.prepare('UPDATE tracks SET date_added = ? WHERE id = ?');
          try {
            for (final row in rows) {
              final id = row['id'] as int;
              final filePath = row['file_path'] as String;
              try {
                final file = File(filePath);
                if (file.existsSync()) {
                  final createdMs = file.statSync().changed.millisecondsSinceEpoch;
                  stmt.execute([createdMs, id]);
                }
              } catch (_) {
                // Keep existing date_added if the file cannot be stat'd.
              }
            }
          } finally {
            stmt.dispose();
          }
        });
      }
      _db.execute('PRAGMA user_version = 2');
    }
  }

  // ---------------------------------------------------------------------------
  // Row mappers
  // ---------------------------------------------------------------------------

  Track _mapTrack(Row row) {
    return Track(
      id: row['id'] as int,
      title: row['title'] as String,
      artist: row['artist'] as String,
      albumArtist: row['album_artist'] as String?,
      album: row['album'] as String?,
      genre: row['genre'] as String?,
      year: row['year'] as int?,
      trackNumber: row['track_number'] as int?,
      discNumber: row['disc_number'] as int?,
      duration: Duration(milliseconds: row['duration_ms'] as int),
      filePath: row['file_path'] as String,
      fileSize: row['file_size'] as int,
      bitrate: row['bitrate'] as int?,
      sampleRate: row['sample_rate'] as int?,
      channels: row['channels'] as int?,
      codec: row['codec'] as String?,
      coverPath: row['cover_path'] as String?,
      lyrics: row['lyrics'] as String?,
      dateAdded:
          DateTime.fromMillisecondsSinceEpoch(row['date_added'] as int),
      dateModified:
          DateTime.fromMillisecondsSinceEpoch(row['date_modified'] as int),
    );
  }

  Album _mapAlbum(Row row) {
    final addedMs = row.keys.contains('date_added') ? row['date_added'] as int? : null;
    return Album(
      id: row['id'] as int,
      title: row['title'] as String,
      artist: row['artist'] as String?,
      year: row['year'] as int?,
      coverPath: row['cover_path'] as String?,
      trackCount: row['track_count'] as int? ?? 0,
      dateAdded: addedMs != null
          ? DateTime.fromMillisecondsSinceEpoch(addedMs)
          : null,
    );
  }

  Artist _mapArtist(Row row) {
    return Artist(
      id: row['id'] as int,
      name: row['name'] as String,
      imagePath: row['image_path'] as String?,
      albumCount: row['album_count'] as int? ?? 0,
      trackCount: row['track_count'] as int? ?? 0,
    );
  }

  Playlist _mapPlaylist(Row row, {List<int>? trackIds}) {
    return Playlist(
      id: row['id'] as String,
      name: row['name'] as String,
      createdAt:
          DateTime.fromMillisecondsSinceEpoch(row['created_at'] as int),
      isBuiltIn: (row['is_built_in'] as int) == 1,
      trackIds: trackIds ?? const [],
    );
  }

  // ---------------------------------------------------------------------------
  // Track queries
  // ---------------------------------------------------------------------------

  List<Track> getAllTracks() {
    final result = _db.select(
        'SELECT * FROM tracks ORDER BY title COLLATE NOCASE, artist COLLATE NOCASE, id');
    return result.map(_mapTrack).toList();
  }

  List<Track> getTracksByAlbum(int albumId) {
    final albumRow = _db.select('SELECT title, artist FROM albums WHERE id = ?', [albumId]);
    if (albumRow.isEmpty) return [];
    final title = albumRow.first['title'] as String;
    final artist = albumRow.first['artist'] as String?;

    final result = artist != null
        ? _db.select(
            'SELECT * FROM tracks WHERE album = ? AND artist = ? ORDER BY disc_number, track_number',
            [title, artist],
          )
        : _db.select(
            'SELECT * FROM tracks WHERE album = ? ORDER BY disc_number, track_number',
            [title],
          );
    return result.map(_mapTrack).toList();
  }

  List<Track> getTracksByArtist(String artistName) {
    final result = _db.select(
      'SELECT * FROM tracks WHERE artist = ? ORDER BY album, disc_number, track_number',
      [artistName],
    );
    return result.map(_mapTrack).toList();
  }

  Track? getTrackByPath(String filePath) {
    final result =
        _db.select('SELECT * FROM tracks WHERE file_path = ?', [filePath]);
    return result.isEmpty ? null : _mapTrack(result.first);
  }

  static String _likePattern(String query) {
    final escaped =
        query.replaceAll(r'\', r'\\').replaceAll('%', r'\%').replaceAll('_', r'\_');
    return '%$escaped%';
  }

  List<Track> searchTracks(String query) {
    final pattern = _likePattern(query);
    final result = _db.select(
      '''SELECT * FROM tracks
         WHERE title LIKE ? ESCAPE '\\'
            OR artist LIKE ? ESCAPE '\\'
            OR album LIKE ? ESCAPE '\\'
            OR genre LIKE ? ESCAPE '\\'
         ORDER BY title COLLATE NOCASE, artist COLLATE NOCASE, id''',
      [pattern, pattern, pattern, pattern],
    );
    return result.map(_mapTrack).toList();
  }

  List<Album> searchAlbums(String query) {
    final pattern = _likePattern(query);
    final result = _db.select(
      '''SELECT a.*, COUNT(t.id) AS track_count
         FROM albums a
         LEFT JOIN tracks t ON t.album = a.title AND (a.artist IS NULL OR t.artist = a.artist)
         WHERE a.title LIKE ? ESCAPE '\\'
            OR a.artist LIKE ? ESCAPE '\\'
            OR t.genre LIKE ? ESCAPE '\\'
         GROUP BY a.id
         ORDER BY a.title COLLATE NOCASE, a.artist COLLATE NOCASE, a.id''',
      [pattern, pattern, pattern],
    );
    return result.map(_mapAlbum).toList();
  }

  List<Artist> searchArtists(String query) {
    final pattern = _likePattern(query);
    final result = _db.select(
      '''SELECT ar.*,
                COUNT(DISTINCT t.id)    AS track_count,
                COUNT(DISTINCT t.album) AS album_count
         FROM artists ar
         LEFT JOIN tracks t ON t.artist = ar.name
         WHERE ar.name LIKE ? ESCAPE '\\'
            OR t.genre LIKE ? ESCAPE '\\'
         GROUP BY ar.id
         ORDER BY ar.name COLLATE NOCASE, ar.id''',
      [pattern, pattern],
    );
    return result.map(_mapArtist).toList();
  }

  // ---------------------------------------------------------------------------
  // Track mutations
  // ---------------------------------------------------------------------------

  int upsertTrack({
    required String title,
    required String artist,
    String? albumArtist,
    String? album,
    String? genre,
    int? year,
    int? trackNumber,
    int? discNumber,
    required Duration duration,
    required String filePath,
    required int fileSize,
    int? bitrate,
    int? sampleRate,
    int? channels,
    String? codec,
    String? coverPath,
    String? lyrics,
    required DateTime dateAdded,
    required DateTime dateModified,
  }) {
    _db.execute(
      '''INSERT INTO tracks
           (title, artist, album_artist, album, genre, year, track_number,
            disc_number, duration_ms, file_path, file_size, bitrate,
            sample_rate, channels, codec, cover_path, lyrics,
            date_added, date_modified)
         VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)
         ON CONFLICT(file_path) DO UPDATE SET
           title=excluded.title, artist=excluded.artist,
           album_artist=excluded.album_artist, album=excluded.album,
           genre=excluded.genre, year=excluded.year,
           track_number=excluded.track_number, disc_number=excluded.disc_number,
           duration_ms=excluded.duration_ms, file_size=excluded.file_size,
           bitrate=excluded.bitrate, sample_rate=excluded.sample_rate,
           channels=excluded.channels, codec=excluded.codec,
           cover_path=excluded.cover_path, lyrics=excluded.lyrics,
           date_added=excluded.date_added,
           date_modified=excluded.date_modified''',
      [
        title, artist, albumArtist, album, genre, year, trackNumber,
        discNumber, duration.inMilliseconds, filePath, fileSize, bitrate,
        sampleRate, channels, codec, coverPath, lyrics,
        dateAdded.millisecondsSinceEpoch,
        dateModified.millisecondsSinceEpoch,
      ],
    );
    return _db.lastInsertRowId;
  }

  void deleteTrackByPath(String filePath) {
    _db.execute('DELETE FROM tracks WHERE file_path = ?', [filePath]);
  }

  /// Returns a map of normalized lowercase file path -> (fileSize, modifiedMs, coverPath)
  /// so full scans can skip unchanged files cleanly.
  Map<String, ({int fileSize, int modifiedMs, String? coverPath})>
      getExistingTrackSignatures() {
    final rows = _db.select(
        'SELECT file_path, file_size, date_modified, cover_path FROM tracks');
    final map = <String, ({int fileSize, int modifiedMs, String? coverPath})>{};
    for (final row in rows) {
      final path = p.normalize(row['file_path'] as String).toLowerCase();
      map[path] = (
        fileSize: row['file_size'] as int,
        modifiedMs: row['date_modified'] as int,
        coverPath: row['cover_path'] as String?,
      );
    }
    return map;
  }

  /// Removes tracks that were deleted from disk or belong to removed folders,
  /// while preserving tracks whose configured root folder is temporarily
  /// unavailable (e.g. an unmounted drive). Also prunes orphaned albums/artists.
  void cleanupAfterScan({
    required Set<String> presentPathsLower,
    required List<String> unmountedFolders,
  }) {
    final unmountedPrefixes = unmountedFolders
        .map((f) => '${p.normalize(f).toLowerCase()}${p.separator}')
        .toList();
    final unmountedExact =
        unmountedFolders.map((f) => p.normalize(f).toLowerCase()).toSet();

    bool isUnderUnmounted(String normLower) {
      if (unmountedExact.contains(normLower)) return true;
      for (final prefix in unmountedPrefixes) {
        if (normLower.startsWith(prefix)) return true;
      }
      return false;
    }

    final rows = _db.select('SELECT id, file_path FROM tracks');
    final toDelete = <int>[];
    for (final row in rows) {
      final id = row['id'] as int;
      final normLower = p.normalize(row['file_path'] as String).toLowerCase();
      if (!presentPathsLower.contains(normLower) &&
          !isUnderUnmounted(normLower)) {
        toDelete.add(id);
      }
    }

    if (toDelete.isEmpty) return;

    transaction(() {
      final stmt = _db.prepare('DELETE FROM tracks WHERE id = ?');
      try {
        for (final id in toDelete) {
          stmt.execute([id]);
        }
      } finally {
        stmt.dispose();
      }
      _db.execute('''
        DELETE FROM albums WHERE id NOT IN (
          SELECT DISTINCT a.id FROM albums a
          INNER JOIN tracks t
            ON t.album = a.title AND (a.artist IS NULL OR t.artist = a.artist)
        )
      ''');
      _db.execute('''
        DELETE FROM artists WHERE name NOT IN (
          SELECT DISTINCT artist FROM tracks
        )
      ''');
    });
  }

  // ---------------------------------------------------------------------------
  // Album queries & mutations
  // ---------------------------------------------------------------------------

  List<Album> getAllAlbums() {
    final result = _db.select('''
      SELECT a.*, COUNT(t.id) AS track_count, MAX(t.date_added) AS date_added
      FROM albums a
      LEFT JOIN tracks t ON t.album = a.title AND (a.artist IS NULL OR t.artist = a.artist)
      GROUP BY a.id
      ORDER BY a.title COLLATE NOCASE, a.artist COLLATE NOCASE, a.id
    ''');
    return result.map(_mapAlbum).toList();
  }

  int upsertAlbum({
    required String title,
    String? artist,
    int? year,
    String? coverPath,
  }) {
    _db.execute(
      '''INSERT OR IGNORE INTO albums (title, artist, year, cover_path)
         VALUES (?, ?, ?, ?)''',
      [title, artist, year, coverPath],
    );
    return _db.lastInsertRowId;
  }

  // ---------------------------------------------------------------------------
  // Artist queries & mutations
  // ---------------------------------------------------------------------------

  List<Artist> getAllArtists() {
    final result = _db.select('''
      SELECT ar.*,
             COUNT(DISTINCT t.id)    AS track_count,
             COUNT(DISTINCT t.album) AS album_count
      FROM artists ar
      LEFT JOIN tracks t ON t.artist = ar.name
      GROUP BY ar.id
      ORDER BY ar.name COLLATE NOCASE, ar.id
    ''');
    return result.map(_mapArtist).toList();
  }

  int upsertArtist({required String name}) {
    _db.execute(
      'INSERT OR IGNORE INTO artists (name) VALUES (?)',
      [name],
    );
    return _db.lastInsertRowId;
  }

  List<Album> getArtistAlbums(int artistId) {
    final rows = _db.select('SELECT name FROM artists WHERE id = ?', [artistId]);
    if (rows.isEmpty) return [];
    final artistName = rows.first['name'] as String;
    final result = _db.select('''
      SELECT a.*, COUNT(t.id) AS track_count
      FROM albums a
      LEFT JOIN tracks t ON t.album = a.title AND (a.artist IS NULL OR t.artist = a.artist)
      WHERE a.artist = ?
      GROUP BY a.id
      ORDER BY a.year DESC, a.title COLLATE NOCASE
    ''', [artistName]);
    return result.map(_mapAlbum).toList();
  }

  List<Track> getArtistTracks(int artistId) {
    final rows = _db.select('SELECT name FROM artists WHERE id = ?', [artistId]);
    if (rows.isEmpty) return [];
    return getTracksByArtist(rows.first['name'] as String);
  }

  Album? getAlbumByTitle(String title) {
    final rows = _db.select('''
      SELECT a.*, COUNT(t.id) AS track_count
      FROM albums a
      LEFT JOIN tracks t ON t.album = a.title AND (a.artist IS NULL OR t.artist = a.artist)
      WHERE a.title = ?
      GROUP BY a.id
      LIMIT 1
    ''', [title]);
    return rows.isEmpty ? null : _mapAlbum(rows.first);
  }

  Artist? getArtistByName(String name) {
    final rows = _db.select('''
      SELECT ar.*,
             COUNT(DISTINCT t.id)    AS track_count,
             COUNT(DISTINCT t.album) AS album_count
      FROM artists ar
      LEFT JOIN tracks t ON t.artist = ar.name
      WHERE ar.name = ?
      GROUP BY ar.id
      LIMIT 1
    ''', [name]);
    return rows.isEmpty ? null : _mapArtist(rows.first);
  }

  List<Track> getTracksByGenre(String genre) {
    final rows = _db.select(
      'SELECT * FROM tracks WHERE genre LIKE ? ORDER BY album, disc_number, track_number',
      ['%$genre%'],
    );
    return rows.map(_mapTrack).toList();
  }

  List<Album> getAlbumsByGenre(String genre) {
    final rows = _db.select('''
      SELECT a.*, COUNT(t.id) AS track_count
      FROM albums a
      INNER JOIN tracks t ON t.album = a.title AND (a.artist IS NULL OR t.artist = a.artist)
      WHERE t.genre LIKE ?
      GROUP BY a.id
      ORDER BY a.title COLLATE NOCASE
    ''', ['%$genre%']);
    return rows.map(_mapAlbum).toList();
  }

  // ---------------------------------------------------------------------------
  // Playlist queries & mutations
  // ---------------------------------------------------------------------------

  List<Playlist> getPlaylists() {
    final rows = _db.select(
        'SELECT * FROM playlists ORDER BY is_built_in DESC, name COLLATE NOCASE');
    return rows.map((row) {
      final id = row['id'] as String;
      final trackRows = _db.select(
        'SELECT track_id FROM playlist_tracks WHERE playlist_id = ? ORDER BY position',
        [id],
      );
      final trackIds =
          trackRows.map((r) => r['track_id'] as int).toList();
      return _mapPlaylist(row, trackIds: trackIds);
    }).toList();
  }

  Playlist createPlaylist({required String id, required String name}) {
    final now = DateTime.now();
    _db.execute(
      'INSERT INTO playlists (id, name, created_at, is_built_in) VALUES (?, ?, ?, 0)',
      [id, name, now.millisecondsSinceEpoch],
    );
    return Playlist(id: id, name: name, createdAt: now);
  }

  void deletePlaylist(String id) {
    // Prevent deleting built-in playlists.
    _db.execute(
      'DELETE FROM playlists WHERE id = ? AND is_built_in = 0',
      [id],
    );
  }

  void addTrackToPlaylist(String playlistId, int trackId) {
    final posResult = _db.select(
      'SELECT COALESCE(MAX(position), -1) + 1 AS next_pos FROM playlist_tracks WHERE playlist_id = ?',
      [playlistId],
    );
    final nextPos = posResult.first['next_pos'] as int;
    _db.execute(
      'INSERT OR IGNORE INTO playlist_tracks (playlist_id, track_id, position) VALUES (?, ?, ?)',
      [playlistId, trackId, nextPos],
    );
  }

  void removeTrackFromPlaylist(String playlistId, int trackId) {
    _db.execute(
      'DELETE FROM playlist_tracks WHERE playlist_id = ? AND track_id = ?',
      [playlistId, trackId],
    );
  }

  List<Track> getPlaylistTracks(String playlistId) {
    final result = _db.select(
      '''SELECT t.* FROM tracks t
         INNER JOIN playlist_tracks pt ON pt.track_id = t.id
         WHERE pt.playlist_id = ?
         ORDER BY pt.position''',
      [playlistId],
    );
    return result.map(_mapTrack).toList();
  }

  // ---------------------------------------------------------------------------
  // Play history
  // ---------------------------------------------------------------------------

  void addToHistory(int trackId) {
    _db.execute(
      '''INSERT INTO play_history (track_id, played_at)
         SELECT id, ? FROM tracks WHERE id = ?''',
      [DateTime.now().millisecondsSinceEpoch, trackId],
    );
  }

  List<Track> getHistory({int limit = 100}) {
    final result = _db.select(
      '''SELECT t.* FROM tracks t
         INNER JOIN play_history ph ON ph.track_id = t.id
         ORDER BY ph.played_at DESC
         LIMIT ?''',
      [limit],
    );
    return result.map(_mapTrack).toList();
  }

  // ---------------------------------------------------------------------------
  // Stats & maintenance
  // ---------------------------------------------------------------------------

  Map<String, int> getStats() {
    int count(String table) {
      final r = _db.select('SELECT COUNT(*) AS c FROM $table');
      return r.first['c'] as int;
    }

    return {
      'tracks': count('tracks'),
      'albums': count('albums'),
      'artists': count('artists'),
      'playlists': count('playlists'),
    };
  }

  void clearLibrary() {
    _db.execute('DELETE FROM play_history');
    _db.execute('DELETE FROM playlist_tracks');
    _db.execute('DELETE FROM tracks');
    _db.execute('DELETE FROM albums');
    _db.execute('DELETE FROM artists');
  }

  /// Runs [action] inside a transaction for batch operations.
  void transaction(void Function() action) {
    _db.execute('BEGIN');
    try {
      action();
      _db.execute('COMMIT');
    } catch (e) {
      _db.execute('ROLLBACK');
      rethrow;
    }
  }

  void dispose() {
    _db.dispose();
  }
}
