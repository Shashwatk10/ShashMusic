// SPDX-License-Identifier: GPL-3.0-only
// Copyright 2026 Shashwat Kushwaha

import 'package:shash_music/data/database.dart';
import 'package:shash_music/data/models/track.dart';
import 'package:shash_music/data/models/album.dart';
import 'package:shash_music/data/models/artist.dart';

/// Read‑only façade over [AppDatabase] for library queries.
class LibraryService {
  LibraryService({required AppDatabase database}) : _db = database;

  final AppDatabase _db;

  Future<List<Album>> getAllAlbums() => _db.getAllAlbums();

  Future<List<Track>> getAllTracks() => _db.getAllTracks();

  Future<List<Artist>> getAllArtists() => _db.getAllArtists();

  Future<List<Track>> getAlbumTracks(int albumId) =>
      _db.getAlbumTracks(albumId);

  Future<List<Album>> getArtistAlbums(int artistId) =>
      _db.getArtistAlbums(artistId);

  Future<List<Track>> getArtistTracks(int artistId) =>
      _db.getArtistTracks(artistId);

  Future<List<Track>> search(String query) => _db.search(query);
}
