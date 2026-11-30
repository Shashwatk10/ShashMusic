// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Shashwat Kushwaha

import 'package:equatable/equatable.dart';

/// Represents a single audio track in the library.
class Track extends Equatable {
  final int id;
  final String title;
  final String artist;
  final String? albumArtist;
  final String? album;
  final String? genre;
  final int? year;
  final int? trackNumber;
  final int? discNumber;
  final Duration duration;
  final String filePath;
  final int fileSize;
  final int? bitrate;
  final int? sampleRate;
  final int? channels;
  final String? codec;
  final String? coverPath;
  final String? lyrics;
  final DateTime dateAdded;
  final DateTime dateModified;

  const Track({
    required this.id,
    required this.title,
    required this.artist,
    this.albumArtist,
    this.album,
    this.genre,
    this.year,
    this.trackNumber,
    this.discNumber,
    required this.duration,
    required this.filePath,
    required this.fileSize,
    this.bitrate,
    this.sampleRate,
    this.channels,
    this.codec,
    this.coverPath,
    this.lyrics,
    required this.dateAdded,
    required this.dateModified,
  });

  Track copyWith({
    int? id,
    String? title,
    String? artist,
    String? albumArtist,
    String? album,
    String? genre,
    int? year,
    int? trackNumber,
    int? discNumber,
    Duration? duration,
    String? filePath,
    int? fileSize,
    int? bitrate,
    int? sampleRate,
    int? channels,
    String? codec,
    String? coverPath,
    String? lyrics,
    DateTime? dateAdded,
    DateTime? dateModified,
  }) {
    return Track(
      id: id ?? this.id,
      title: title ?? this.title,
      artist: artist ?? this.artist,
      albumArtist: albumArtist ?? this.albumArtist,
      album: album ?? this.album,
      genre: genre ?? this.genre,
      year: year ?? this.year,
      trackNumber: trackNumber ?? this.trackNumber,
      discNumber: discNumber ?? this.discNumber,
      duration: duration ?? this.duration,
      filePath: filePath ?? this.filePath,
      fileSize: fileSize ?? this.fileSize,
      bitrate: bitrate ?? this.bitrate,
      sampleRate: sampleRate ?? this.sampleRate,
      channels: channels ?? this.channels,
      codec: codec ?? this.codec,
      coverPath: coverPath ?? this.coverPath,
      lyrics: lyrics ?? this.lyrics,
      dateAdded: dateAdded ?? this.dateAdded,
      dateModified: dateModified ?? this.dateModified,
    );
  }

  @override
  List<Object?> get props => [id, filePath];

  @override
  String toString() => 'Track(id: $id, title: $title, artist: $artist)';
}
