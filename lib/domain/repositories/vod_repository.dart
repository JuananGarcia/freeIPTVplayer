import '../entities/media_language.dart';
import '../entities/movie_entity.dart';
import '../entities/series_entity.dart';

/// A titled row of VOD items, as rendered by the "Películas y series" screen.
class VodRow {
  const VodRow({
    required this.title,
    required this.movies,
    required this.series,
    this.subtitle,
  });

  final String title;
  final String? subtitle;
  final List<MovieEntity> movies;
  final List<SeriesEntity> series;

  bool get isEmpty => movies.isEmpty && series.isEmpty;

  int get length => movies.length + series.length;

  String get countLabel {
    if (series.isNotEmpty && movies.isEmpty) {
      final seasons = series.fold(0, (sum, s) => sum + s.seasonCount);
      return '$seasons temporadas';
    }
    return '$length títulos';
  }
}

abstract interface class VodRepository {
  Stream<List<MovieEntity>> watchMovies({
    int? playlistId,
    String? genre,
    MediaLanguage? language,
    String? search,
    MediaLanguage? preferredLanguage,
    int limit,
  });

  Stream<List<SeriesEntity>> watchSeries({
    int? playlistId,
    String? genre,
    MediaLanguage? language,
    String? search,
    MediaLanguage? preferredLanguage,
    int limit,
  });

  Future<MovieEntity?> getMovie(int id);

  /// Loads a series **with** its seasons and episodes populated.
  Future<SeriesEntity?> getSeriesWithEpisodes(int id);

  Future<EpisodeEntity?> getEpisode(int id);

  /// Distinct genres present in the library, most populated first.
  Future<List<String>> getGenres({int? playlistId});

  /// The rows shown on the VOD screen: recently added, per-genre and, when
  /// there is watch history, a "because you watched" row.
  Stream<List<VodRow>> watchVodRows({
    int? playlistId,
    MediaLanguage? preferredLanguage,
  });

  /// Simple recommendations: titles sharing a genre with what the user has
  /// been watching, falling back to the newest additions when there is no
  /// history yet.
  Future<VodRow> getRecommendations({
    int? playlistId,
    MediaLanguage? preferredLanguage,
    int limit = 12,
  });

  Future<void> setMovieFavorite(int movieId, {required bool isFavorite});

  Future<void> setSeriesFavorite(int seriesId, {required bool isFavorite});
}
