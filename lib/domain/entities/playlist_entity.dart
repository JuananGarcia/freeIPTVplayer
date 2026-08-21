import 'package:equatable/equatable.dart';

/// Where a playlist's raw M3U text came from.
enum PlaylistSourceType {
  /// Remote `http(s)` URL, re-fetchable on refresh.
  url,

  /// A file the user picked from disk; the path is kept for re-reads.
  file,

  /// Text the user pasted; there is nothing to refresh from.
  text;

  static PlaylistSourceType fromName(String? name) {
    if (name == null) return PlaylistSourceType.text;
    for (final type in PlaylistSourceType.values) {
      if (type.name == name) return type;
    }
    return PlaylistSourceType.text;
  }

  /// Only URL and file sources can be re-read without user interaction.
  bool get isRefreshable => this != PlaylistSourceType.text;
}

/// A user-added M3U list. Several may coexist; each keeps its own name,
/// origin and last-refresh timestamp.
class PlaylistEntity extends Equatable {
  const PlaylistEntity({
    required this.id,
    required this.name,
    required this.sourceType,
    required this.source,
    required this.createdAt,
    required this.updatedAt,
    this.channelCount = 0,
    this.movieCount = 0,
    this.seriesCount = 0,
    this.lastError,
    this.isRefreshing = false,
  });

  final int id;
  final String name;
  final PlaylistSourceType sourceType;

  /// URL for [PlaylistSourceType.url], absolute path for
  /// [PlaylistSourceType.file], empty for pasted text.
  final String source;

  final DateTime createdAt;

  /// Timestamp of the last successful parse.
  final DateTime updatedAt;

  final int channelCount;
  final int movieCount;
  final int seriesCount;

  /// Message from the last failed refresh, or null if the last run succeeded.
  final String? lastError;

  final bool isRefreshing;

  int get totalItems => channelCount + movieCount + seriesCount;

  bool get canRefresh => sourceType.isRefreshable;

  PlaylistEntity copyWith({
    String? name,
    PlaylistSourceType? sourceType,
    String? source,
    DateTime? updatedAt,
    int? channelCount,
    int? movieCount,
    int? seriesCount,
    String? lastError,
    bool clearError = false,
    bool? isRefreshing,
  }) => PlaylistEntity(
    id: id,
    name: name ?? this.name,
    sourceType: sourceType ?? this.sourceType,
    source: source ?? this.source,
    createdAt: createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    channelCount: channelCount ?? this.channelCount,
    movieCount: movieCount ?? this.movieCount,
    seriesCount: seriesCount ?? this.seriesCount,
    lastError: clearError ? null : (lastError ?? this.lastError),
    isRefreshing: isRefreshing ?? this.isRefreshing,
  );

  @override
  List<Object?> get props => [
    id,
    name,
    sourceType,
    source,
    createdAt,
    updatedAt,
    channelCount,
    movieCount,
    seriesCount,
    lastError,
    isRefreshing,
  ];
}
