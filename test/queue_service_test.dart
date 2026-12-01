// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Shashwat Kushwaha

import 'package:flutter_test/flutter_test.dart';
import 'package:shash_music/data/models/track.dart';
import 'package:shash_music/services/queue_service.dart';

Track _track(int id) => Track(
      id: id,
      title: 'Track $id',
      artist: 'Artist $id',
      duration: const Duration(minutes: 3),
      filePath: 'C:/music/$id.mp3',
      fileSize: 1000,
      dateAdded: DateTime(2026),
      dateModified: DateTime(2026),
    );

void main() {
  test('QueueService navigation, repeat, shuffle, reorder, removeAt', () {
    final q = QueueService();
    q.setQueue([_track(1), _track(2), _track(3)], startIndex: 0);

    expect(q.currentTrack?.id, 1);
    expect(q.next(), isTrue);
    expect(q.currentTrack?.id, 2);
    expect(q.next(), isTrue);
    expect(q.currentTrack?.id, 3);
    expect(q.next(), isFalse);

    q.repeatMode = RepeatMode.all;
    expect(q.next(), isTrue);
    expect(q.currentTrack?.id, 1);

    q.repeatMode = RepeatMode.one;
    expect(q.next(), isTrue);
    expect(q.currentTrack?.id, 1);

    q.repeatMode = RepeatMode.none;
    q.reorder(2, 0);
    expect(q.queue.first.id, 3);
    expect(q.currentTrack?.id, 1);

    q.removeAt(0);
    expect(q.queue, hasLength(2));
    expect(q.currentTrack?.id, 1);

    q.shuffleMode = ShuffleMode.on;
    expect(q.currentTrack?.id, 1);
    expect(q.currentIndex, 0);
  });

  test('setShuffledQueue & RepeatMode.all never repeat before full cycle or twice in a row',
      () {
    final q = QueueService();
    final tracks = List.generate(10, _track);
    q.setShuffledQueue(tracks);
    q.repeatMode = RepeatMode.all;

    final firstPass = <int>{q.currentTrack!.id};
    var prevId = q.currentTrack!.id;
    for (var i = 0; i < 9; i++) {
      expect(q.next(), isTrue);
      final id = q.currentTrack!.id;
      expect(id, isNot(prevId));
      firstPass.add(id);
      prevId = id;
    }
    expect(firstPass, hasLength(10));

    // Wrap around to second pass: first track must differ from last track.
    expect(q.next(), isTrue);
    expect(q.currentTrack!.id, isNot(prevId));
  });
}
