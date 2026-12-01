// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Shashwat Kushwaha

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_taglib/flutter_taglib.dart';
import 'package:path/path.dart' as p;
import 'package:shash_music/data/models/lyric_line.dart';

/// Parses embedded lyrics from audio files (ID3 SYLT/USLT, Vorbis/FLAC, MP4,
/// and LRC timestamps). Prefers timed lyrics over plain when both exist.
class LyricsParser {
  LyricsParser._();

  static final RegExp _lrcTagRegex =
      RegExp(r'\[(\d{1,3}):(\d{2})(?:[.:](\d{1,3}))?\]');
  static final RegExp _wordTagRegex =
      RegExp(r'<(\d{1,3}):(\d{2})(?:[.:](\d{1,3}))?>([^<]*)');

  /// Extracts embedded lyrics from [filePath] (run off UI thread when scanning,
  /// or async on track load).
  static TrackLyrics? extractFromFile(String filePath) {
    final file = File(filePath);
    if (!file.existsSync()) return null;

    final ext = filePath.toLowerCase();

    // 1. Check binary ID3v2 SYLT (timed) for MP3 / ID3-tagged files.
    if (ext.endsWith('.mp3')) {
      final sylt = _readId3Sylt(file);
      if (sylt != null && sylt.lines.isNotEmpty) return sylt;
    }

    // 2. Check FLAC Vorbis comments directly for SYNCEDLYRICS / LYRICS.
    if (ext.endsWith('.flac')) {
      final flacLyrics = _readFlacLyrics(file);
      if (flacLyrics != null && !flacLyrics.isEmpty) return flacLyrics;
    }

    // 3. Fallback to TagLib properties (USLT, Vorbis LYRICS/UNSYNCEDLYRICS, MP4 ©lyr).
    final tag = TagLibFile.open(filePath);
    if (tag != null) {
      try {
        final props = tag.properties;
        final synced = props['SYNCEDLYRICS']?.join('\n').trim() ?? '';
        if (synced.isNotEmpty) {
          final parsed = parseText(synced);
          if (parsed.isTimed) return parsed;
        }
        final raw =
            (props['LYRICS'] ?? props['UNSYNCEDLYRICS'])?.join('\n').trim() ??
                '';
        if (raw.isNotEmpty) {
          return parseText(raw);
        }
      } finally {
        tag.close();
      }
    }

    // 4. Local .lrc sidecar file next to the audio file.
    try {
      final lrcFile = File(p.setExtension(filePath, '.lrc'));
      if (lrcFile.existsSync()) {
        final raw = lrcFile.readAsStringSync();
        if (raw.trim().isNotEmpty) {
          final parsed = parseText(raw);
          if (!parsed.isEmpty) return parsed;
        }
      }
    } catch (_) {}

    return null;
  }

  /// Parses raw text (either LRC timed or plain text).
  static TrackLyrics parseText(String raw) {
    final normalized = raw.replaceAll('\r\n', '\n').replaceAll('\r', '\n').trim();
    if (normalized.isEmpty) {
      return const TrackLyrics(lines: [], isTimed: false);
    }

    final timedLines = <LyricLine>[];
    final plainLines = <LyricLine>[];

    for (final rawLine in normalized.split('\n')) {
      final matches = _lrcTagRegex.allMatches(rawLine).toList();
      if (matches.isNotEmpty) {
        final textPart = rawLine.replaceAll(_lrcTagRegex, '').trim();
        final words = _parseEnhancedWords(textPart);
        final cleanText = words.isNotEmpty
            ? words.map((w) => w.text).join().trim()
            : textPart;
        final isBg = cleanText.startsWith('(') && cleanText.endsWith(')');
        for (final m in matches) {
          final ts = _parseTimestamp(m.group(1)!, m.group(2)!, m.group(3));
          timedLines.add(LyricLine(
            timestamp: ts,
            text: cleanText,
            words: words,
            isBackground: isBg,
          ));
        }
      } else {
        final trimmed = rawLine.trim();
        // Skip LRC metadata tags like [ar:Artist], [ti:Title], [offset:0].
        if (RegExp(r'^\[[a-zA-Z]+:.*\]$').hasMatch(trimmed)) continue;
        plainLines.add(LyricLine(text: trimmed));
      }
    }

    if (timedLines.isNotEmpty) {
      timedLines.sort((a, b) => a.timestamp!.compareTo(b.timestamp!));
      return TrackLyrics(lines: timedLines, isTimed: true);
    }

    return TrackLyrics(lines: plainLines, isTimed: false);
  }

  static List<LyricWord> _parseEnhancedWords(String text) {
    final matches = _wordTagRegex.allMatches(text).toList();
    if (matches.isEmpty) return const [];
    return [
      for (final m in matches)
        LyricWord(
          timestamp: _parseTimestamp(m.group(1)!, m.group(2)!, m.group(3)),
          text: m.group(4) ?? '',
        ),
    ];
  }

  static Duration _parseTimestamp(String minStr, String secStr, String? msStr) {
    final min = int.tryParse(minStr) ?? 0;
    final sec = int.tryParse(secStr) ?? 0;
    var ms = 0;
    if (msStr != null && msStr.isNotEmpty) {
      if (msStr.length == 1) {
        ms = (int.tryParse(msStr) ?? 0) * 100;
      } else if (msStr.length == 2) {
        ms = (int.tryParse(msStr) ?? 0) * 10;
      } else {
        ms = int.tryParse(msStr.substring(0, 3)) ?? 0;
      }
    }
    return Duration(minutes: min, seconds: sec, milliseconds: ms);
  }

  // ── Binary ID3v2 SYLT reader ──────────────────────────────────────────

  static TrackLyrics? _readId3Sylt(File file) {
    try {
      final raf = file.openSync(mode: FileMode.read);
      try {
        final header = raf.readSync(10);
        if (header.length < 10 ||
            header[0] != 0x49 ||
            header[1] != 0x44 ||
            header[2] != 0x33) {
          return null;
        }
        final version = header[3];
        if (version < 3 || version > 4) return null;
        final tagSize = _syncSafeInt(header, 6);
        final tagBytes = raf.readSync(tagSize.clamp(0, 4 * 1024 * 1024));

        var offset = 0;
        // Skip extended header if present (bit 6).
        if ((header[5] & 0x40) != 0 && tagBytes.length >= 4) {
          final extSize = version == 4
              ? _syncSafeInt(tagBytes, 0)
              : _bigEndianInt(tagBytes, 0);
          offset += extSize;
        }

        while (offset + 10 <= tagBytes.length) {
          final frameId = ascii.decode(
            tagBytes.sublist(offset, offset + 4),
            allowInvalid: true,
          );
          if (frameId.codeUnits.every((c) => c == 0)) break;

          final frameSize = version == 4
              ? _syncSafeInt(tagBytes, offset + 4)
              : _bigEndianInt(tagBytes, offset + 4);
          offset += 10;
          if (frameSize <= 0 || offset + frameSize > tagBytes.length) break;

          if (frameId == 'SYLT') {
            final parsed =
                _parseSyltFrame(tagBytes.sublist(offset, offset + frameSize));
            if (parsed != null && parsed.lines.isNotEmpty) return parsed;
          }
          offset += frameSize;
        }
      } finally {
        raf.closeSync();
      }
    } catch (_) {
      return null;
    }
    return null;
  }

  static TrackLyrics? _parseSyltFrame(Uint8List data) {
    if (data.length < 7) return null;
    final encoding = data[0];
    // bytes 1..3: language, byte 4: timestamp format (2 = ms), byte 5: content type
    final tsFormat = data[4];
    if (tsFormat != 2) return null; // Only millisecond timestamps supported.

    var pos = 6;
    // Skip content descriptor (null-terminated in encoding).
    final descEnd = _findNullTerminator(data, pos, encoding);
    if (descEnd < 0) return null;
    pos = descEnd + _terminatorSize(encoding);

    final lines = <LyricLine>[];
    final currentText = StringBuffer();
    Duration? lineStart;

    while (pos < data.length) {
      final textEnd = _findNullTerminator(data, pos, encoding);
      if (textEnd < 0) break;
      final segment = _decodeText(data.sublist(pos, textEnd), encoding);
      pos = textEnd + _terminatorSize(encoding);
      if (pos + 4 > data.length) break;
      final ms = _bigEndianInt(data, pos);
      pos += 4;

      final ts = Duration(milliseconds: ms);
      lineStart ??= ts;
      currentText.write(segment);

      if (segment.contains('\n') || segment.contains('\r')) {
        final cleaned = currentText.toString().trim();
        if (cleaned.isNotEmpty) {
          lines.add(LyricLine(timestamp: lineStart, text: cleaned));
        }
        currentText.clear();
        lineStart = null;
      }
    }

    final remaining = currentText.toString().trim();
    if (remaining.isNotEmpty && lineStart != null) {
      lines.add(LyricLine(timestamp: lineStart, text: remaining));
    }

    return lines.isEmpty ? null : TrackLyrics(lines: lines, isTimed: true);
  }

  // ── FLAC Vorbis comment reader ────────────────────────────────────────

  static TrackLyrics? _readFlacLyrics(File file) {
    try {
      final raf = file.openSync(mode: FileMode.read);
      try {
        final magic = raf.readSync(4);
        if (magic.length < 4 || ascii.decode(magic, allowInvalid: true) != 'fLaC') {
          return null;
        }
        String? synced;
        String? unsynced;
        var isLast = false;
        while (!isLast) {
          final blockHeader = raf.readSync(4);
          if (blockHeader.length < 4) break;
          isLast = (blockHeader[0] & 0x80) != 0;
          final type = blockHeader[0] & 0x7F;
          final length =
              (blockHeader[1] << 16) | (blockHeader[2] << 8) | blockHeader[3];
          if (type == 4 && length > 0 && length < 4 * 1024 * 1024) {
            final block = raf.readSync(length);
            final comments = _parseVorbisComments(block);
            synced = comments['SYNCEDLYRICS'];
            unsynced = comments['LYRICS'] ?? comments['UNSYNCEDLYRICS'];
            break;
          } else {
            raf.setPositionSync(raf.positionSync() + length);
          }
        }

        if (synced != null && synced.trim().isNotEmpty) {
          final parsed = parseText(synced);
          if (parsed.isTimed) return parsed;
        }
        if (unsynced != null && unsynced.trim().isNotEmpty) {
          return parseText(unsynced);
        }
      } finally {
        raf.closeSync();
      }
    } catch (_) {
      return null;
    }
    return null;
  }

  static Map<String, String> _parseVorbisComments(Uint8List block) {
    final result = <String, String>{};
    if (block.length < 8) return result;
    final bd = ByteData.sublistView(block);
    var offset = 0;
    final vendorLen = bd.getUint32(offset, Endian.little);
    offset += 4 + vendorLen;
    if (offset + 4 > block.length) return result;
    final count = bd.getUint32(offset, Endian.little);
    offset += 4;
    for (var i = 0; i < count && offset + 4 <= block.length; i++) {
      final len = bd.getUint32(offset, Endian.little);
      offset += 4;
      if (offset + len > block.length) break;
      final entry = utf8.decode(block.sublist(offset, offset + len), allowMalformed: true);
      offset += len;
      final eq = entry.indexOf('=');
      if (eq > 0) {
        final key = entry.substring(0, eq).toUpperCase();
        if (key == 'LYRICS' || key == 'UNSYNCEDLYRICS' || key == 'SYNCEDLYRICS') {
          result[key] = entry.substring(eq + 1);
        }
      }
    }
    return result;
  }

  // ── Encoding helpers ──────────────────────────────────────────────────

  static int _syncSafeInt(Uint8List b, int offset) =>
      ((b[offset] & 0x7F) << 21) |
      ((b[offset + 1] & 0x7F) << 14) |
      ((b[offset + 2] & 0x7F) << 7) |
      (b[offset + 3] & 0x7F);

  static int _bigEndianInt(Uint8List b, int offset) =>
      (b[offset] << 24) |
      (b[offset + 1] << 16) |
      (b[offset + 2] << 8) |
      b[offset + 3];

  static int _terminatorSize(int encoding) =>
      (encoding == 1 || encoding == 2) ? 2 : 1;

  static int _findNullTerminator(Uint8List data, int start, int encoding) {
    if (encoding == 1 || encoding == 2) {
      for (var i = start; i + 1 < data.length; i += 2) {
        if (data[i] == 0 && data[i + 1] == 0) return i;
      }
    } else {
      for (var i = start; i < data.length; i++) {
        if (data[i] == 0) return i;
      }
    }
    return -1;
  }

  static String _decodeText(Uint8List bytes, int encoding) {
    if (bytes.isEmpty) return '';
    switch (encoding) {
      case 0:
        return latin1.decode(bytes, allowInvalid: true);
      case 1: // UTF-16 with BOM
        if (bytes.length >= 2) {
          if (bytes[0] == 0xFF && bytes[1] == 0xFE) {
            return _decodeUtf16(bytes.sublist(2), Endian.little);
          }
          if (bytes[0] == 0xFE && bytes[1] == 0xFF) {
            return _decodeUtf16(bytes.sublist(2), Endian.big);
          }
        }
        return _decodeUtf16(bytes, Endian.little);
      case 2: // UTF-16BE without BOM
        return _decodeUtf16(bytes, Endian.big);
      case 3:
      default:
        return utf8.decode(bytes, allowMalformed: true);
    }
  }

  static String _decodeUtf16(Uint8List bytes, Endian endian) {
    final bd = ByteData.sublistView(bytes);
    final units = <int>[];
    for (var i = 0; i + 1 < bytes.length; i += 2) {
      units.add(bd.getUint16(i, endian));
    }
    return String.fromCharCodes(units);
  }
}
