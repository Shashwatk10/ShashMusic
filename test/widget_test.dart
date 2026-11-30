// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Shashwat Kushwaha

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shash_music/core/theme.dart';

void main() {
  test('ShashMusicTheme builds dark Material 3 theme with default accent', () {
    final theme = ShashMusicTheme.build();
    expect(theme.useMaterial3, isTrue);
    expect(theme.brightness, Brightness.dark);
    expect(theme.scaffoldBackgroundColor, ShashMusicTheme.darkBackground);
  });
}
