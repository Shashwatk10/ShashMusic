// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Shashwat Kushwaha

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:shash_music/ui/widgets/miniplayer_dialog.dart';

void main() {
  for (final dpr in [1.0, 1.5, 2.0]) {
    testWidgets('MiniplayerDialog centers card and closes cleanly at dpr $dpr',
        (tester) async {
      tester.view.devicePixelRatio = dpr;
      tester.view.physicalSize = Size(1280 * dpr, 720 * dpr);
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => RepaintBoundary(
            key: MiniplayerDialog.captureKey,
            child: child ?? const SizedBox.shrink(),
          ),
          home: Scaffold(
            body: Builder(
              builder: (context) => Center(
                child: ElevatedButton(
                  onPressed: () => MiniplayerDialog.show(context),
                  child: const Text('Open'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));

      expect(MiniplayerDialog.isOpen.value, isTrue);
      expect(find.text('Miniplayer'), findsOneWidget);
      expect(find.text('Coming in a future update'), findsOneWidget);

      final cardCenter = tester.getCenter(find.text('Miniplayer'));
      // Centered horizontally on 1280 logical px window.
      expect((cardCenter.dx - 640.0).abs(), lessThan(2.0));

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      expect(MiniplayerDialog.isOpen.value, isFalse);
      expect(find.text('Miniplayer'), findsNothing);
    });
  }
}
