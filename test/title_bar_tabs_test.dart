// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Shashwat Kushwaha

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:shash_music/core/theme.dart';
import 'package:shash_music/services/audio_service.dart';
import 'package:shash_music/services/playback_service.dart';
import 'package:shash_music/services/queue_service.dart';
import 'package:shash_music/ui/shell/title_bar.dart';

void main() {
  const tabs = ['ALBUMS', 'TRACKS', 'ARTISTS', 'FOLDERS', 'PLAYLISTS'];

  for (final width in [1440.0, 1100.0, 960.0, 820.0, 800.0]) {
    testWidgets('TitleBar shows all 5 tabs without clipping at width $width',
        (tester) async {
      tester.view.physicalSize = Size(width, 600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      var selected = 0;
      final audio = AudioService(testMode: true);
      final queue = QueueService();
      final playback = PlaybackService(audioService: audio, queueService: queue);
      addTearDown(playback.dispose);

      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: playback,
          child: MaterialApp(
            theme: ShashMusicTheme.build(),
            home: Scaffold(
              body: TitleBar(
                currentTabIndex: selected,
                tabs: tabs,
                onTabChanged: (i) => selected = i,
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      for (var i = 0; i < tabs.length; i++) {
        final tabFinder = find.text(tabs[i]);
        expect(tabFinder, findsOneWidget);
        final rect = tester.getRect(tabFinder);
        expect(rect.right, lessThanOrEqualTo(width));
        await tester.tap(tabFinder);
        await tester.pump();
        expect(selected, i);
      }

      if (width <= 800.0) {
        expect(find.byTooltip('Search'), findsOneWidget);
      }
      expect(tester.takeException(), isNull);
    });
  }
}
