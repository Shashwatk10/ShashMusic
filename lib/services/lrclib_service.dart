// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Shashwat Kushwaha

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:sqlite3/sqlite3.dart';

import 'package:shash_music/core/constants.dart';
import 'package:shash_music/data/models/lyric_line.dart';
import 'package:shash_music/data/models/track.dart';
import 'package:shash_music/services/lyrics_parser.dart';

/// SQLite-cached LRCLIB client using Dart's built-in [HttpClient].
///
/// Never writes into the user's music files. Respects offline mode and
/// caches "not found" results for 7 days.
class LrclibService {
  LrclibService(
    String dbPath, {
    String baseUrl = 'https://lrclib.net',
    Duration timeout = const Duration(seconds: 8),
    void Function(String message)? logger,
  })  : _db = sqlite3.open(dbPath),
        _baseUrl = baseUrl,
        _timeout = timeout,
        _logger = logger {
    _db.execute('''
      CREATE TABLE IF NOT EXISTS lyrics_cache (
        cache_key     TEXT PRIMARY KEY,
        synced_lyrics TEXT,
        plain_lyrics  TEXT,
        instrumental  INTEGER NOT NULL DEFAULT 0,
        not_found     INTEGER NOT NULL DEFAULT 0,
        is_online     INTEGER NOT NULL DEFAULT 1,
        fetched_at    INTEGER NOT NULL
      );
    ''');
    // Keep existing cached lyrics when upgrading older database schemas.
    final cols = _db.select('PRAGMA table_info(lyrics_cache)');
    final hasIsOnline = cols.any((r) => r['name'] == 'is_online');
    if (!hasIsOnline) {
      _db.execute(
          'ALTER TABLE lyrics_cache ADD COLUMN is_online INTEGER NOT NULL DEFAULT 1');
    }
  }

  final Database _db;
  final String _baseUrl;
  final Duration _timeout;
  final void Function(String message)? _logger;
  int _cacheVersion = 0;
  int get cacheVersion => _cacheVersion;

  static const Duration _notFoundTtl = Duration(days: 7);

  static String _cacheKey(Track t) =>
      '${t.title.toLowerCase()}|${t.artist.toLowerCase()}|${(t.album ?? '').toLowerCase()}|${t.duration.inSeconds}';

  /// Resolves lyrics in order:
  /// 1. Embedded in [track.filePath]
  /// 2. Local `lyrics.db` cache
  /// 3. Online lookup at `lrclib.net` if [onlineEnabled] is `true`
  Future<TrackLyrics?> resolveLyrics(
    Track track, {
    required bool onlineEnabled,
    TrackLyrics? Function(String filePath)? embeddedExtractor,
  }) async {
    // 1. Embedded & local sidecar (.lrc) lyrics (always off UI isolate when reading disk)
    final TrackLyrics? embedded;
    if (embeddedExtractor != null) {
      embedded = embeddedExtractor(track.filePath);
    } else {
      final path = track.filePath;
      embedded = await Isolate.run(() => _extractLyricsInIsolate(path));
    }
    if (embedded != null && !embedded.isEmpty) return embedded;
    if (track.lyrics != null && track.lyrics!.trim().isNotEmpty) {
      final parsed = LyricsParser.parseText(track.lyrics!);
      if (!parsed.isEmpty) return parsed;
    }

    // 2. Local cache
    final key = _cacheKey(track);
    final cached = _readCache(key);
    if (cached != null) {
      if (cached.notFound) {
        final age = DateTime.now().difference(cached.fetchedAt);
        if (age < _notFoundTtl) return null;
      } else {
        return cached.toTrackLyrics();
      }
    }

    // 3. Online LRCLIB lookup
    if (!onlineEnabled) return null;
    final artistLower = track.artist.trim().toLowerCase();
    if (track.title.trim().isEmpty ||
        artistLower.isEmpty ||
        artistLower == 'unknown artist' ||
        artistLower == 'unknown') {
      return null;
    }

    return _fetchFromLrclib(track, key);
  }

  Future<TrackLyrics?> _fetchFromLrclib(Track track, String cacheKey) async {
    final client = HttpClient()..connectionTimeout = _timeout;
    try {
      final params = <String, String>{
        'track_name': track.title,
        'artist_name': track.artist,
        if (track.album != null &&
            track.album!.trim().isNotEmpty &&
            track.album!.toLowerCase() != 'unknown album')
          'album_name': track.album!,
        if (track.duration.inSeconds > 0)
          'duration': '${track.duration.inSeconds}',
      };
      final uri = Uri.parse('$_baseUrl/api/get').replace(queryParameters: params);
      final req = await client.getUrl(uri).timeout(_timeout);
      const clientId =
          '${AppConstants.appName} v${AppConstants.version} (${AppConstants.githubUrl})';
      req.headers.set(HttpHeaders.userAgentHeader, clientId);
      req.headers.set('Lrclib-Client', clientId);

      final res = await req.close().timeout(_timeout);
      if (res.statusCode == 404) {
        _writeCache(cacheKey, notFound: true);
        return null;
      }
      if (res.statusCode != 200) {
        _logger?.call('LRCLIB HTTP ${res.statusCode} for ${track.title}');
        return null;
      }

      final body = await res.transform(utf8.decoder).join().timeout(_timeout);
      final json = jsonDecode(body) as Map<String, dynamic>;
      final instrumental = json['instrumental'] == true;
      final synced = (json['syncedLyrics'] as String?)?.trim();
      final plain = (json['plainLyrics'] as String?)?.trim();

      if (!instrumental &&
          (synced == null || synced.isEmpty) &&
          (plain == null || plain.isEmpty)) {
        _writeCache(cacheKey, notFound: true);
        return null;
      }

      _writeCache(
        cacheKey,
        syncedLyrics: synced,
        plainLyrics: plain,
        instrumental: instrumental,
      );

      return _CachedEntry(
        syncedLyrics: synced,
        plainLyrics: plain,
        instrumental: instrumental,
        notFound: false,
        fetchedAt: DateTime.now(),
      ).toTrackLyrics();
    } catch (e) {
      // Transient failure: log quietly, do not cache not-found so it retries on a later play.
      _logger?.call('LRCLIB error for ${track.title}: $e');
      return null;
    } finally {
      client.close(force: true);
    }
  }

  _CachedEntry? _readCache(String key) {
    final rows = _db.select(
      'SELECT * FROM lyrics_cache WHERE cache_key = ?',
      [key],
    );
    if (rows.isEmpty) return null;
    final r = rows.first;
    return _CachedEntry(
      syncedLyrics: r['synced_lyrics'] as String?,
      plainLyrics: r['plain_lyrics'] as String?,
      instrumental: (r['instrumental'] as int) == 1,
      notFound: (r['not_found'] as int) == 1,
      fetchedAt: DateTime.fromMillisecondsSinceEpoch(r['fetched_at'] as int),
    );
  }

  void _writeCache(
    String key, {
    String? syncedLyrics,
    String? plainLyrics,
    bool instrumental = false,
    bool notFound = false,
  }) {
    _db.execute(
      '''INSERT INTO lyrics_cache
           (cache_key, synced_lyrics, plain_lyrics, instrumental, not_found, fetched_at)
         VALUES (?, ?, ?, ?, ?, ?)
         ON CONFLICT(cache_key) DO UPDATE SET
           synced_lyrics=excluded.synced_lyrics,
           plain_lyrics=excluded.plain_lyrics,
           instrumental=excluded.instrumental,
           not_found=excluded.not_found,
           fetched_at=excluded.fetched_at''',
      [
        key,
        syncedLyrics,
        plainLyrics,
        instrumental ? 1 : 0,
        notFound ? 1 : 0,
        DateTime.now().millisecondsSinceEpoch,
      ],
    );
  }

  void clearCache() {
    _db.execute('DELETE FROM lyrics_cache WHERE is_online = 1');
    _cacheVersion++;
  }

  void dispose() {
    _db.dispose();
  }
}

class _CachedEntry {
  _CachedEntry({
    this.syncedLyrics,
    this.plainLyrics,
    required this.instrumental,
    required this.notFound,
    required this.fetchedAt,
  });

  final String? syncedLyrics;
  final String? plainLyrics;
  final bool instrumental;
  final bool notFound;
  final DateTime fetchedAt;

  TrackLyrics? toTrackLyrics() {
    if (instrumental) {
      return const TrackLyrics(
        lines: [LyricLine(text: 'Instrumental')],
        isTimed: false,
        isInstrumental: true,
      );
    }
    if (syncedLyrics != null && syncedLyrics!.isNotEmpty) {
      final parsed = LyricsParser.parseText(syncedLyrics!);
      if (parsed.isTimed) return parsed;
    }
    if (plainLyrics != null && plainLyrics!.isNotEmpty) {
      return LyricsParser.parseText(plainLyrics!);
    }
    return null;
  }
}

TrackLyrics? _extractLyricsInIsolate(String path) =>
    LyricsParser.extractFromFile(path);
