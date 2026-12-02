// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Shashwat Kushwaha

import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

/// Extracts 5 harmonious background colors from an album cover off the UI thread.
class PaletteService {
  PaletteService._();

  static const List<Color> defaultPalette = [
    Color(0xFF141318),
    Color(0xFF28254A),
    Color(0xFF3E3A6E),
    Color(0xFF56508F),
    Color(0xFF1E1B2E),
  ];

  static final Map<String, List<Color>> _cache = {};

  /// Returns the cached palette synchronously if already extracted, or `null`.
  static List<Color>? getCachedPalette(String? coverPath) {
    if (coverPath == null || coverPath.isEmpty) return defaultPalette;
    return _cache[coverPath];
  }

  static Future<List<Color>> extractPalette(String? coverPath) async {
    if (coverPath == null || coverPath.isEmpty) return defaultPalette;
    final cached = _cache[coverPath];
    if (cached != null) return cached;

    try {
      final file = File(coverPath);
      if (!file.existsSync()) return defaultPalette;
      final bytes = await file.readAsBytes();
      final codec = await ui.instantiateImageCodec(
        bytes,
        targetWidth: 32,
        targetHeight: 32,
      );
      final frame = await codec.getNextFrame();
      final byteData =
          await frame.image.toByteData(format: ui.ImageByteFormat.rawRgba);
      frame.image.dispose();
      codec.dispose();

      if (byteData == null) return defaultPalette;
      final raw = byteData.buffer.asUint8List();

      final colors = await Isolate.run(() => _quantizeRgba(raw));
      if (_cache.length > 100) {
        _cache.remove(_cache.keys.first);
      }
      _cache[coverPath] = colors;
      return colors;
    } catch (_) {
      return defaultPalette;
    }
  }

  static List<Color> _quantizeRgba(Uint8List rgba) {
    // Group pixels into quantized hue/luminance buckets to get 5 distinct tones.
    final buckets = <int, _Bucket>{};
    for (var i = 0; i + 3 < rgba.length; i += 4) {
      final r = rgba[i];
      final g = rgba[i + 1];
      final b = rgba[i + 2];
      final a = rgba[i + 3];
      if (a < 128) continue;

      final key = ((r >> 5) << 6) | ((g >> 5) << 3) | (b >> 5);
      final bucket = buckets.putIfAbsent(key, () => _Bucket());
      bucket.r += r;
      bucket.g += g;
      bucket.b += b;
      bucket.count++;
    }

    if (buckets.isEmpty) return defaultPalette;

    final sorted = buckets.values.toList()
      ..sort((a, b) => b.score.compareTo(a.score));

    final result = <Color>[];
    for (final b in sorted) {
      final c = b.color;
      // Skip near-identical colors to keep variety.
      final tooClose = result.any((existing) =>
          (existing.r - c.r).abs() +
              (existing.g - c.g).abs() +
              (existing.b - c.b).abs() <
          0.18);
      if (!tooClose || result.isEmpty) {
        result.add(c);
      }
      if (result.length == 5) break;
    }

    // Handle monochrome / single-color covers by synthesizing darker/tinted variants.
    final base = result.first;
    final hsl = HSLColor.fromColor(base);
    while (result.length < 5) {
      final idx = result.length;
      final shifted = hsl
          .withLightness((hsl.lightness * (0.25 + idx * 0.14)).clamp(0.06, 0.55))
          .withHue((hsl.hue + idx * 14) % 360)
          .toColor();
      result.add(shifted);
    }

    // Ensure index 0 is deep enough so the fluid background has rich contrast.
    final darkest = result.reduce((a, b) {
      final la = 0.299 * a.r + 0.587 * a.g + 0.114 * a.b;
      final lb = 0.299 * b.r + 0.587 * b.g + 0.114 * b.b;
      return la < lb ? a : b;
    });
    result.remove(darkest);
    result.insert(0, Color.lerp(darkest, const Color(0xFF0E0D12), 0.45)!);
    return result;
  }

  /// Maps an extracted [palette] into **exactly four** colours dark enough
  /// for crisp white text (all with relative luminance < 0.5). Monochrome /
  /// B&W covers produce four smooth greys rather than plain black.
  static List<Color> meshColorsFrom(List<Color> palette) {
    final source = palette.isEmpty ? defaultPalette : palette;
    final isMonochrome =
        source.every((c) => HSLColor.fromColor(c).saturation < 0.08);
    if (isMonochrome) {
      // Four smooth neutral greys with luminance < 0.5 (never plain black).
      return const [
        Color(0xFF17171B),
        Color(0xFF26262C),
        Color(0xFF383840),
        Color(0xFF4B4B55),
      ];
    }

    final mapped = <Color>[];
    for (final raw in source) {
      final darkened = _ensureDarkForWhiteText(raw);
      final tooClose = mapped.any((e) =>
          (e.r - darkened.r).abs() +
              (e.g - darkened.g).abs() +
              (e.b - darkened.b).abs() <
          0.12);
      if (!tooClose || mapped.isEmpty) {
        mapped.add(darkened);
      }
      if (mapped.length == 4) break;
    }

    // Derive darker or lighter shades (still luminance < 0.5) if < 4 colours.
    final baseHsl = HSLColor.fromColor(mapped.first);
    var step = 1;
    while (mapped.length < 4) {
      final l = (baseHsl.lightness + (step.isOdd ? 0.08 * step : -0.05 * step))
          .clamp(0.06, 0.38);
      final candidate = _ensureDarkForWhiteText(
        baseHsl
            .withLightness(l)
            .withHue((baseHsl.hue + step * 18) % 360)
            .toColor(),
      );
      mapped.add(candidate);
      step++;
    }
    return mapped.take(4).toList();
  }

  static Color _ensureDarkForWhiteText(Color c) {
    final hsl = HSLColor.fromColor(c);
    var adjusted = hsl.withLightness(hsl.lightness.clamp(0.06, 0.40)).toColor();
    // Double-check relative luminance < 0.45 (well under 0.5).
    var l = hsl.lightness.clamp(0.06, 0.40);
    while (adjusted.computeLuminance() >= 0.45 && l > 0.05) {
      l = (l - 0.05).clamp(0.05, 0.40);
      adjusted = hsl.withLightness(l).toColor();
    }
    return adjusted;
  }
}

class _Bucket {
  int r = 0;
  int g = 0;
  int b = 0;
  int count = 0;

  Color get color => Color.fromARGB(
        255,
        (r / count).round().clamp(0, 255),
        (g / count).round().clamp(0, 255),
        (b / count).round().clamp(0, 255),
      );

  double get score {
    final avgR = r / count;
    final avgG = g / count;
    final avgB = b / count;
    final maxC = [avgR, avgG, avgB].reduce((a, b) => a > b ? a : b);
    final minC = [avgR, avgG, avgB].reduce((a, b) => a < b ? a : b);
    final satBoost = 1.0 + ((maxC - minC) / 255.0) * 2.5;
    return count * satBoost;
  }
}
