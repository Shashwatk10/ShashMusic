// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Shashwat Kushwaha

import 'package:shash_music/data/database.dart';
import 'package:shash_music/data/models/album.dart';
import 'package:shash_music/data/models/artist.dart';
import 'package:shash_music/data/models/track.dart';

/// Read-only façade over [AppDatabase] for library queries.
class LibraryService {
  LibraryService({required AppDatabase database}) : _db = database;

  final AppDatabase _db;

  Future<List<Album>> getAlbums() => Future.value(_db.getAllAlbums());
  Future<List<Album>> getAllAlbums() => getAlbums();

  Future<List<Track>> getTracks() => Future.value(_db.getAllTracks());
  Future<List<Track>> getAllTracks() => getTracks();

  Future<List<Artist>> getArtists() => Future.value(_db.getAllArtists());
  Future<List<Artist>> getAllArtists() => getArtists();

  Future<List<Track>> getAlbumTracks(int albumId) =>
      Future.value(_db.getTracksByAlbum(albumId));

  Future<List<Album>> getArtistAlbums(int artistId) =>
      Future.value(_db.getArtistAlbums(artistId));

  Future<List<Track>> getArtistTracks(int artistId) =>
      Future.value(_db.getArtistTracks(artistId));

  Future<List<Track>> search(String query) =>
      Future.value(_db.searchTracks(query));

  Future<Album?> getAlbumByTitle(String title) =>
      Future.value(_db.getAlbumByTitle(title));

  Future<Artist?> getArtistByName(String name) =>
      Future.value(_db.getArtistByName(name));

  Future<List<Track>> getTracksByGenre(String genre) =>
      Future.value(_db.getTracksByGenre(genre));

  Future<List<Album>> getAlbumsByGenre(String genre) =>
      Future.value(_db.getAlbumsByGenre(genre));
}
