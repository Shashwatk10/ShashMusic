// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Shashwat Kushwaha

import 'package:flutter_test/flutter_test.dart';
import 'package:shash_music/services/lyrics_parser.dart';

void main() {
  test('parses LRC with multiple timestamps, Hindi text, and sorting', () {
    const raw = '''
[ti:Test Song]
[00:10.50][00:40.00]तुम ही हो
[00:05.00]First line
''';
    final parsed = LyricsParser.parseText(raw);
    expect(parsed.isTimed, isTrue);
    expect(parsed.lines, hasLength(3));
    expect(parsed.lines[0].timestamp, const Duration(seconds: 5));
    expect(parsed.lines[0].text, 'First line');
    expect(parsed.lines[1].timestamp, const Duration(seconds: 10, milliseconds: 500));
    expect(parsed.lines[1].text, 'तुम ही हो');
    expect(parsed.lines[2].timestamp, const Duration(seconds: 40));
    expect(parsed.lines[2].text, 'तुम ही हो');
  });

  test('parses enhanced word timestamps', () {
    const raw = '[00:01.00]<00:01.00>Hello <00:01.50>world';
    final parsed = LyricsParser.parseText(raw);
    expect(parsed.isTimed, isTrue);
    expect(parsed.lines.first.text, 'Hello world');
    expect(parsed.lines.first.words, hasLength(2));
    expect(parsed.lines.first.words[1].timestamp,
        const Duration(seconds: 1, milliseconds: 500));
  });

  test('falls back to plain lyrics when no timestamps exist', () {
    const raw = 'Line one\nLine two';
    final parsed = LyricsParser.parseText(raw);
    expect(parsed.isTimed, isFalse);
    expect(parsed.lines, hasLength(2));
  });
}
