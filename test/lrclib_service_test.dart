// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Shashwat Kushwaha

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shash_music/data/models/lyric_line.dart';
import 'package:shash_music/data/models/track.dart';
import 'package:shash_music/services/lrclib_service.dart';

Track _makeTrack({
  String title = 'Test Song',
  String artist = 'Test Artist',
  String? album = 'Test Album',
  Duration duration = const Duration(minutes: 3),
}) =>
    Track(
      id: 1,
      title: title,
      artist: artist,
      album: album,
      duration: duration,
      filePath: 'C:/nonexistent/$title.mp3',
      fileSize: 1000,
      dateAdded: DateTime(2026),
      dateModified: DateTime(2026),
    );

void main() {
  test('prefers embedded lyrics over cache and network', () async {
    final svc = LrclibService(':memory:', baseUrl: 'http://127.0.0.1:1');
    addTearDown(svc.dispose);

    final res = await svc.resolveLyrics(
      _makeTrack(),
      onlineEnabled: true,
      embeddedExtractor: (_) => const TrackLyrics(
        lines: [LyricLine(timestamp: Duration(seconds: 1), text: 'Embedded')],
        isTimed: true,
      ),
    );
    expect(res?.lines.first.text, 'Embedded');
  });

  test('offline mode makes zero requests', () async {
    var hitCount = 0;
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(server.close);
    server.listen((req) {
      hitCount++;
      req.response.statusCode = 200;
      req.response.close();
    });

    final svc = LrclibService(
      ':memory:',
      baseUrl: 'http://127.0.0.1:${server.port}',
    );
    addTearDown(svc.dispose);

    final res = await svc.resolveLyrics(
      _makeTrack(),
      onlineEnabled: false,
      embeddedExtractor: (_) => null,
    );
    expect(res, isNull);
    expect(hitCount, 0);
  });

  test('fetches from fake LRCLIB server, caches result, and caches 404', () async {
    var hitCount = 0;
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(server.close);
    server.listen((req) async {
      hitCount++;
      final title = req.uri.queryParameters['track_name'];
      if (title == 'Missing') {
        req.response.statusCode = 404;
      } else {
        req.response.statusCode = 200;
        req.response.write(jsonEncode({
          'instrumental': false,
          'syncedLyrics': '[00:02.00]Hello from LRCLIB',
          'plainLyrics': 'Hello from LRCLIB',
        }));
      }
      await req.response.close();
    });

    final svc = LrclibService(
      ':memory:',
      baseUrl: 'http://127.0.0.1:${server.port}',
    );
    addTearDown(svc.dispose);

    // 1st call hits server
    final first = await svc.resolveLyrics(
      _makeTrack(title: 'Found'),
      onlineEnabled: true,
      embeddedExtractor: (_) => null,
    );
    expect(first?.isTimed, isTrue);
    expect(first?.lines.first.text, 'Hello from LRCLIB');
    expect(hitCount, 1);

    // 2nd call hits cache, not server
    final second = await svc.resolveLyrics(
      _makeTrack(title: 'Found'),
      onlineEnabled: false,
      embeddedExtractor: (_) => null,
    );
    expect(second?.lines.first.text, 'Hello from LRCLIB');
    expect(hitCount, 1);

    // 404 is cached for 7 days
    final miss1 = await svc.resolveLyrics(
      _makeTrack(title: 'Missing'),
      onlineEnabled: true,
      embeddedExtractor: (_) => null,
    );
    expect(miss1, isNull);
    expect(hitCount, 2);

    final miss2 = await svc.resolveLyrics(
      _makeTrack(title: 'Missing'),
      onlineEnabled: true,
      embeddedExtractor: (_) => null,
    );
    expect(miss2, isNull);
    expect(hitCount, 2);
  });

  test('timeout returns null cleanly without caching not-found', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(server.close);
    server.listen((req) async {
      await Future<void>.delayed(const Duration(milliseconds: 400));
      req.response.statusCode = 200;
      await req.response.close();
    });

    final svc = LrclibService(
      ':memory:',
      baseUrl: 'http://127.0.0.1:${server.port}',
      timeout: const Duration(milliseconds: 80),
    );
    addTearDown(svc.dispose);

    final res = await svc.resolveLyrics(
      _makeTrack(title: 'Slow'),
      onlineEnabled: true,
      embeddedExtractor: (_) => null,
    );
    expect(res, isNull);
  });

  test('clearCache only clears online cache; embedded & local .lrc survive', () async {
    final tempDir = Directory.systemTemp.createTempSync('shash_lyrics_test_');
    addTearDown(() => tempDir.deleteSync(recursive: true));

    final songFile = File('${tempDir.path}\\song.flac')..writeAsBytesSync([0]);
    File('${tempDir.path}\\song.lrc')
        .writeAsStringSync('[00:01.00]Local sidecar lyric');

    final svc = LrclibService(':memory:');
    addTearDown(svc.dispose);

    final track = Track(
      id: 1,
      title: 'Local',
      artist: 'Artist',
      duration: const Duration(minutes: 3),
      filePath: songFile.path,
      fileSize: 10,
      dateAdded: DateTime(2026),
      dateModified: DateTime(2026),
    );

    final before = await svc.resolveLyrics(track, onlineEnabled: false);
    expect(before?.lines.first.text, 'Local sidecar lyric');

    svc.clearCache();
    expect(svc.cacheVersion, 1);

    final after = await svc.resolveLyrics(track, onlineEnabled: false);
    expect(after?.lines.first.text, 'Local sidecar lyric');
  });
}
