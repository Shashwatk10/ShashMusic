// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Shashwat Kushwaha

import 'dart:isolate';

import 'package:shash_music/data/database.dart';
import 'package:shash_music/data/models/album.dart';
import 'package:shash_music/data/models/artist.dart';
import 'package:shash_music/data/models/track.dart';

/// Read-only façade over [AppDatabase] that executes SQLite queries off the UI
/// isolate whenever backed by an on-disk database file.
class LibraryService {
  LibraryService({required AppDatabase database}) : _db = database;

  final AppDatabase _db;

  Future<T> _read<T>(T Function(AppDatabase db) fn) {
    final path = _db.dbPath;
    if (path == ':memory:') {
      return Future.value(fn(_db));
    }
    return Isolate.run(() => _readInIsolate(path, fn));
  }

  Future<List<Album>> getAlbums() => _read((db) => db.getAllAlbums());
  Future<List<Album>> getAllAlbums() => getAlbums();

  Future<List<Track>> getTracks() => _read((db) => db.getAllTracks());
  Future<List<Track>> getAllTracks() => getTracks();

  Future<List<Artist>> getArtists() => _read((db) => db.getAllArtists());
  Future<List<Artist>> getAllArtists() => getArtists();

  Future<List<Track>> getAlbumTracks(int albumId) =>
      _read((db) => db.getTracksByAlbum(albumId));

  Future<List<Album>> getArtistAlbums(int artistId) =>
      _read((db) => db.getArtistAlbums(artistId));

  Future<List<Track>> getArtistTracks(int artistId) =>
      _read((db) => db.getArtistTracks(artistId));

  Future<List<Track>> search(String query) =>
      _read((db) => db.searchTracks(query));

  Future<({List<Album> albums, List<Artist> artists, List<Track> tracks})>
      searchAll(String query) => _read((db) => (
            albums: db.searchAlbums(query),
            artists: db.searchArtists(query),
            tracks: db.searchTracks(query),
          ));

  Future<Album?> getAlbumByTitle(String title) =>
      _read((db) => db.getAlbumByTitle(title));

  Future<Artist?> getArtistByName(String name) =>
      _read((db) => db.getArtistByName(name));

  Future<List<Track>> getTracksByGenre(String genre) =>
      _read((db) => db.getTracksByGenre(genre));

  Future<List<Album>> getAlbumsByGenre(String genre) =>
      _read((db) => db.getAlbumsByGenre(genre));
}

T _readInIsolate<T>(String path, T Function(AppDatabase db) fn) {
  final ro = AppDatabase.readOnly(path);
  try {
    return fn(ro);
  } finally {
    ro.dispose();
  }
}
