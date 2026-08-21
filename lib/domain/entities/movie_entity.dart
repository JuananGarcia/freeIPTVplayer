import 'package:equatable/equatable.dart';

import 'media_language.dart';

/// A VOD film. Lives in its own table/repository from live channels because
/// the two have genuinely different fields and access patterns.
class MovieEntity extends Equatable {
  const MovieEntity({
    required this.id,
    required this.playlistId,
    required this.title,
    required this.url,
    required this.language,
    required this.addedAt,
    this.posterUrl,
    this.genre,
    this.year,
    this.duration,
    this.plot,
    this.rating,
    this.rawGroupTitle,
    this.isFavorite = false,
    this.headers = const {},
  });

  final int id;
  final int playlistId;
  final String title;
  final String url;
  final MediaLanguage language;

  /// When this title first appeared in the library — drives "recently added"
  /// recommendations.
  final DateTime addedAt;

  final String? posterUrl;

  /// Primary genre, derived from `group-title` (e.g. "Cine · Thriller").
  final String? genre;

  final int? year;

  /// Runtime from the `#EXTINF` duration field, when it is a real number.
  final Duration? duration;

  final String? plot;
  final double? rating;
  final String? rawGroupTitle;
  final bool isFavorite;

  /// HTTP headers the provider requires for this stream.
  final Map<String, String> headers;

  /// `2025 · CIENCIA FICCIÓN · 2H 08M` style metadata line.
  String get metaLine {
    final parts = <String>[
      if (year != null) '$year',
      if (genre != null && genre!.isNotEmpty) genre!.toUpperCase(),
      if (duration != null) _formatRuntime(duration!),
    ];
    return parts.join(' · ');
  }

  static String _formatRuntime(Duration d) {
    final hours = d.inHours;
    final minutes = d.inMinutes.remainder(60);
    if (hours == 0) return '${minutes}M';
    return '${hours}H ${minutes.toString().padLeft(2, '0')}M';
  }

  MovieEntity copyWith({bool? isFavorite}) => MovieEntity(
    id: id,
    playlistId: playlistId,
    title: title,
    url: url,
    language: language,
    addedAt: addedAt,
    posterUrl: posterUrl,
    genre: genre,
    year: year,
    duration: duration,
    plot: plot,
    rating: rating,
    rawGroupTitle: rawGroupTitle,
    isFavorite: isFavorite ?? this.isFavorite,
    headers: headers,
  );

  @override
  List<Object?> get props => [
    id,
    playlistId,
    title,
    url,
    language,
    addedAt,
    posterUrl,
    genre,
    year,
    duration,
    plot,
    rating,
    rawGroupTitle,
    isFavorite,
    headers,
  ];
}
