// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Shashwat Kushwaha

import 'package:equatable/equatable.dart';

/// Represents a music album.
class Album extends Equatable {
  final int id;
  final String title;
  final String? artist;
  final int? year;
  final String? coverPath;
  final int trackCount;
  final DateTime? dateAdded;

  const Album({
    required this.id,
    required this.title,
    this.artist,
    this.year,
    this.coverPath,
    this.trackCount = 0,
    this.dateAdded,
  });

  Album copyWith({
    int? id,
    String? title,
    String? artist,
    int? year,
    String? coverPath,
    int? trackCount,
    DateTime? dateAdded,
  }) {
    return Album(
      id: id ?? this.id,
      title: title ?? this.title,
      artist: artist ?? this.artist,
      year: year ?? this.year,
      coverPath: coverPath ?? this.coverPath,
      trackCount: trackCount ?? this.trackCount,
      dateAdded: dateAdded ?? this.dateAdded,
    );
  }

  @override
  List<Object?> get props => [id];

  @override
  String toString() => 'Album(id: $id, title: $title, artist: $artist)';
}
