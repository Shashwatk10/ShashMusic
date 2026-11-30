// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Shashwat Kushwaha

import 'package:equatable/equatable.dart';

/// Represents a user or built-in playlist.
class Playlist extends Equatable {
  /// UUID identifier for user playlists, fixed string for built-in ones.
  final String id;
  final String name;
  final List<int> trackIds;
  final DateTime createdAt;
  final bool isBuiltIn;

  /// Built-in playlist ID for liked tracks.
  static const String likedId = 'liked';

  /// Built-in playlist ID for play history.
  static const String historyId = 'history';

  const Playlist({
    required this.id,
    required this.name,
    this.trackIds = const [],
    required this.createdAt,
    this.isBuiltIn = false,
  });

  /// Creates the built-in "Liked" playlist.
  factory Playlist.liked({DateTime? createdAt}) {
    return Playlist(
      id: likedId,
      name: 'Liked',
      createdAt: createdAt ?? DateTime.now(),
      isBuiltIn: true,
    );
  }

  /// Creates the built-in "History" playlist.
  factory Playlist.history({DateTime? createdAt}) {
    return Playlist(
      id: historyId,
      name: 'History',
      createdAt: createdAt ?? DateTime.now(),
      isBuiltIn: true,
    );
  }

  Playlist copyWith({
    String? id,
    String? name,
    List<int>? trackIds,
    DateTime? createdAt,
    bool? isBuiltIn,
  }) {
    return Playlist(
      id: id ?? this.id,
      name: name ?? this.name,
      trackIds: trackIds ?? this.trackIds,
      createdAt: createdAt ?? this.createdAt,
      isBuiltIn: isBuiltIn ?? this.isBuiltIn,
    );
  }

  @override
  List<Object?> get props => [id];

  @override
  String toString() => 'Playlist(id: $id, name: $name, tracks: ${trackIds.length})';
}
