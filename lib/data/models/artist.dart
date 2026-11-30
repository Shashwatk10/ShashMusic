// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Shashwat Kushwaha

import 'package:equatable/equatable.dart';

/// Represents a music artist.
class Artist extends Equatable {
  final int id;
  final String name;
  final String? imagePath;
  final int albumCount;
  final int trackCount;

  const Artist({
    required this.id,
    required this.name,
    this.imagePath,
    this.albumCount = 0,
    this.trackCount = 0,
  });

  Artist copyWith({
    int? id,
    String? name,
    String? imagePath,
    int? albumCount,
    int? trackCount,
  }) {
    return Artist(
      id: id ?? this.id,
      name: name ?? this.name,
      imagePath: imagePath ?? this.imagePath,
      albumCount: albumCount ?? this.albumCount,
      trackCount: trackCount ?? this.trackCount,
    );
  }

  @override
  List<Object?> get props => [id];

  @override
  String toString() => 'Artist(id: $id, name: $name)';
}
