// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Shashwat Kushwaha

import 'package:flutter_test/flutter_test.dart';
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
}
