import 'package:equatable/equatable.dart';

import 'media_language.dart';

/// A single playable episode.
class EpisodeEntity extends Equatable {
  const EpisodeEntity({
    required this.id,
    required this.seriesId,
    required this.seasonNumber,
    required this.episodeNumber,
    required this.title,
    required this.url,
    this.stillUrl,
    this.duration,
    this.plot,
    this.headers = const {},
  });

  final int id;
  final int seriesId;
  final int seasonNumber;
  final int episodeNumber;
  final String title;
  final String url;
  final String? stillUrl;
  final Duration? duration;
  final String? plot;

  /// HTTP headers the provider requires for this stream.
  final Map<String, String> headers;

  /// `T3 · E4` — the design's episode label.
  String get shortLabel => 'T$seasonNumber · E$episodeNumber';

  @override
  List<Object?> get props => [
    id,
    seriesId,
    seasonNumber,
    episodeNumber,
    title,
    url,
    stillUrl,
    duration,
    plot,
    headers,
  ];
}

/// One season, holding its episodes in broadcast order.
class SeasonEntity extends Equatable {
  const SeasonEntity({
    required this.seasonNumber,
    this.episodes = const [],
    int? episodeCount,
  }) : _episodeCount = episodeCount;

  /// A season known only by its size, for list views.
  ///
  /// List screens need "T3 · 8 capítulos" but never touch the episodes, and
  /// materialising thousands of placeholder objects just to call `.length`
  /// on them is pure garbage-collector pressure.
  const SeasonEntity.summary({
    required this.seasonNumber,
    required int episodeCount,
  }) : episodes = const [],
       _episodeCount = episodeCount;

  final int seasonNumber;
  final List<EpisodeEntity> episodes;

  final int? _episodeCount;

  int get episodeCount => _episodeCount ?? episodes.length;

  /// False when this season was loaded as a summary.
  bool get hasEpisodes => episodes.isNotEmpty;

  @override
  List<Object?> get props => [seasonNumber, episodes, episodeCount];
}

/// A VOD series: `SeriesEntity > SeasonEntity > EpisodeEntity`.
///
/// M3U playlists have no notion of a series, so this hierarchy is rebuilt by
/// the parser from episode titles (`Show S02E05 — Name`) and `group-title`.
class SeriesEntity extends Equatable {
  const SeriesEntity({
    required this.id,
    required this.playlistId,
    required this.title,
    required this.language,
    required this.addedAt,
    this.seasons = const [],
    this.posterUrl,
    this.genre,
    this.year,
    this.plot,
    this.rating,
    this.rawGroupTitle,
    this.isFavorite = false,
  });

  final int id;
  final int playlistId;
  final String title;
  final MediaLanguage language;
  final DateTime addedAt;

  /// Sorted ascending by season number. May be empty when the series row was
  /// loaded without its children (list views do not need them).
  final List<SeasonEntity> seasons;

  final String? posterUrl;
  final String? genre;
  final int? year;
  final String? plot;
  final double? rating;
  final String? rawGroupTitle;
  final bool isFavorite;

  int get seasonCount => seasons.length;

  int get episodeCount =>
      seasons.fold(0, (sum, season) => sum + season.episodeCount);

  /// `T3 · 8 EPISODIOS` style metadata line.
  String get metaLine {
    final parts = <String>[
      if (seasonCount > 0) 'T$seasonCount',
      if (episodeCount > 0) '$episodeCount EPISODIOS',
      if (genre != null && genre!.isNotEmpty) genre!.toUpperCase(),
    ];
    return parts.join(' · ');
  }

  /// First episode of the lowest season — the target of a bare "play" tap.
  EpisodeEntity? get firstEpisode {
    for (final season in seasons) {
      if (season.episodes.isNotEmpty) return season.episodes.first;
    }
    return null;
  }

  /// The episode that follows [episode] across season boundaries.
  EpisodeEntity? episodeAfter(EpisodeEntity episode) {
    final flat = [for (final season in seasons) ...season.episodes];
    final index = flat.indexWhere((e) => e.id == episode.id);
    if (index == -1 || index + 1 >= flat.length) return null;
    return flat[index + 1];
  }

  SeriesEntity copyWith({List<SeasonEntity>? seasons, bool? isFavorite}) =>
      SeriesEntity(
        id: id,
        playlistId: playlistId,
        title: title,
        language: language,
        addedAt: addedAt,
        seasons: seasons ?? this.seasons,
        posterUrl: posterUrl,
        genre: genre,
        year: year,
        plot: plot,
        rating: rating,
        rawGroupTitle: rawGroupTitle,
        isFavorite: isFavorite ?? this.isFavorite,
      );

  @override
  List<Object?> get props => [
    id,
    playlistId,
    title,
    language,
    addedAt,
    seasons,
    posterUrl,
    genre,
    year,
    plot,
    rating,
    rawGroupTitle,
    isFavorite,
  ];
}
