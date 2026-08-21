import 'package:equatable/equatable.dart';

/// What kind of item a progress row points at.
enum PlayableKind {
  channel,
  movie,
  episode;

  static PlayableKind fromName(String? name) {
    if (name == null) return PlayableKind.channel;
    for (final kind in PlayableKind.values) {
      if (kind.name == name) return kind;
    }
    return PlayableKind.channel;
  }
}

/// Playback position for one VOD item, backing "Continuar viendo".
///
/// Positions are stored in whole seconds — the design surfaces minutes, and
/// second precision keeps rows small and comparisons exact.
class ProgressEntity extends Equatable {
  const ProgressEntity({
    required this.id,
    required this.kind,
    required this.itemId,
    required this.title,
    required this.positionSeconds,
    required this.durationSeconds,
    required this.updatedAt,
    this.subtitle,
    this.artworkUrl,
    this.streamUrl,
    this.seriesId,
  });

  final int id;
  final PlayableKind kind;

  /// Id of the movie / episode / channel this refers to.
  final int itemId;

  final String title;

  /// Secondary line, e.g. `T3 · E4 — Marea baja`.
  final String? subtitle;

  final int positionSeconds;

  /// Total runtime; 0 when unknown (live streams).
  final int durationSeconds;

  final DateTime updatedAt;
  final String? artworkUrl;

  /// Kept so the row can resume without another repository round-trip.
  final String? streamUrl;

  /// Set for episodes, so "next episode" can be resolved.
  final int? seriesId;

  Duration get position => Duration(seconds: positionSeconds);

  Duration get duration => Duration(seconds: durationSeconds);

  Duration get remaining =>
      Duration(seconds: (durationSeconds - positionSeconds).clamp(0, 1 << 31));

  /// 0.0 – 1.0. Returns 0 when the duration is unknown.
  double get fraction {
    if (durationSeconds <= 0) return 0;
    return (positionSeconds / durationSeconds).clamp(0.0, 1.0);
  }

  /// Below this the user has barely started; above it they have effectively
  /// finished. Rows outside the band are dropped from "Continue watching".
  static const double _minFraction = 0.02;
  static const double _maxFraction = 0.95;

  bool get isResumable =>
      durationSeconds > 0 &&
      fraction >= _minFraction &&
      fraction <= _maxFraction;

  bool get isFinished => durationSeconds > 0 && fraction > _maxFraction;

  /// `28 MIN` / `1 H 04` — the design's remaining-time badge.
  String get remainingLabel {
    final left = remaining;
    if (left.inHours > 0) {
      return '${left.inHours} H ${left.inMinutes.remainder(60).toString().padLeft(2, '0')}';
    }
    return '${left.inMinutes} MIN';
  }

  ProgressEntity copyWith({
    int? positionSeconds,
    int? durationSeconds,
    DateTime? updatedAt,
  }) => ProgressEntity(
    id: id,
    kind: kind,
    itemId: itemId,
    title: title,
    subtitle: subtitle,
    positionSeconds: positionSeconds ?? this.positionSeconds,
    durationSeconds: durationSeconds ?? this.durationSeconds,
    updatedAt: updatedAt ?? this.updatedAt,
    artworkUrl: artworkUrl,
    streamUrl: streamUrl,
    seriesId: seriesId,
  );

  @override
  List<Object?> get props => [
    id,
    kind,
    itemId,
    title,
    subtitle,
    positionSeconds,
    durationSeconds,
    updatedAt,
    artworkUrl,
    streamUrl,
    seriesId,
  ];
}
