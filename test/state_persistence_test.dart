// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Shashwat Kushwaha

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:shash_music/data/database.dart';
import 'package:shash_music/services/audio_service.dart';
import 'package:shash_music/services/playback_service.dart';
import 'package:shash_music/services/queue_service.dart';
import 'package:shash_music/services/settings_service.dart';

void main() {
  test('SettingsService & PlaybackService persist and restore all state', () async {
    SharedPreferences.setMockInitialValues({});
    final db = AppDatabase(':memory:');
    db.upsertTrack(
      title: 'Song A',
      artist: 'Artist A',
      duration: const Duration(minutes: 4),
      filePath: 'C:/music/a.flac',
      fileSize: 5000,
      dateAdded: DateTime(2026),
      dateModified: DateTime(2026),
    );
    addTearDown(db.dispose);

    final settings = await SettingsService.create();
    settings.setTabSort('albums', 'Year');
    settings.setTabAscending('albums', false);
    settings.tracksGridView = true;
    settings.nowPlayingBgMode = 'gradient';
    settings.audioSpeed = 1.25;
    settings.audioPitch = 0.9;
    settings.volumeBoost = 130.0;
    settings.savedVolume = 0.65;
    settings.savedShuffle = true;
    settings.savedRepeatMode = 'all';
    settings.savedQueuePaths = ['C:/music/a.flac'];
    settings.savedQueueIndex = 0;
    settings.savedPositionMs = 45000;

    // Recreate settings & playback from SharedPreferences
    final settings2 = await SettingsService.create();
    expect(settings2.getTabSort('albums', 'Title'), 'Year');
    expect(settings2.getTabAscending('albums'), isFalse);
    expect(settings2.tracksGridView, isTrue);
    expect(settings2.nowPlayingBgMode, 'gradient');

    final playback = PlaybackService(
      audioService: AudioService(testMode: true),
      queueService: QueueService(),
      database: db,
      settingsService: settings2,
    );
    addTearDown(playback.dispose);

    await playback.restoreState();
    expect(playback.currentTrack?.title, 'Song A');
    expect(playback.volume, 0.65);
    expect(playback.isShuffle, isTrue);
    expect(playback.repeatMode, RepeatMode.all);
    expect(playback.position, const Duration(milliseconds: 45000));
    expect(playback.isPlaying, isFalse);
  });
}
