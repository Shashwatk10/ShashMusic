// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Shashwat Kushwaha

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shash_music/services/palette_service.dart';

void main() {
  test('meshColorsFrom always returns 4 dark colours (luminance < 0.5)', () {
    final bright = [
      Colors.white,
      const Color(0xFFFFF59D),
      const Color(0xFF81D4FA),
    ];
    final out = PaletteService.meshColorsFrom(bright);
    expect(out, hasLength(4));
    for (final c in out) {
      expect(c.computeLuminance(), lessThan(0.5));
    }
  });

  test('meshColorsFrom maps monochrome/B&W palettes to smooth greys, not black', () {
    final bw = [
      Colors.black,
      const Color(0xFF808080),
      Colors.white,
    ];
    final out = PaletteService.meshColorsFrom(bw);
    expect(out, hasLength(4));
    for (final c in out) {
      expect(c.computeLuminance(), lessThan(0.5));
      expect(c.computeLuminance(), greaterThan(0.005));
    }
    expect(out.toSet().length, 4);
  });
}
