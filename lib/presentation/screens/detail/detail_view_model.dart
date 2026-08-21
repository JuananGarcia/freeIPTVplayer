import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../domain/entities/movie_entity.dart';
import '../../../domain/entities/progress_entity.dart';
import '../../../domain/entities/series_entity.dart';
import '../../providers/repository_providers.dart';

/// Identifies the title a detail screen is showing.
sealed class DetailTarget {
  const DetailTarget();

  int get id;
}

class MovieTarget extends DetailTarget {
  const MovieTarget(this.id);

  @override
  final int id;

  @override
  bool operator ==(Object other) => other is MovieTarget && other.id == id;

  @override
  int get hashCode => Object.hash('movie', id);
}

class SeriesTarget extends DetailTarget {
  const SeriesTarget(this.id);

  @override
  final int id;

  @override
  bool operator ==(Object other) => other is SeriesTarget && other.id == id;

  @override
  int get hashCode => Object.hash('series', id);
}

/// Everything the detail screen renders for one title.
class DetailData {
  const DetailData({
    required this.title,
    required this.metaChips,
    this.movie,
    this.series,
    this.plot,
    this.artworkUrl,
    this.progress,
  });

  final String title;

  /// Short facts rendered as chips: year, runtime, quality, genre, language.
  final List<String> metaChips;

  final MovieEntity? movie;
  final SeriesEntity? series;
  final String? plot;
  final String? artworkUrl;

  /// Stored resume point, when the user has already started this title.
  final ProgressEntity? progress;

  bool get isSeries => series != null;

  bool get isFavorite => movie?.isFavorite ?? series?.isFavorite ?? false;

  /// Where a bare "play" tap should start.
  Duration get resumeAt => progress?.isResumable ?? false
      ? progress!.position
      : Duration.zero;

  bool get canResume => resumeAt > Duration.zero;
}

/// Loads a movie or a series (with its seasons) plus its resume point.
final detailProvider = FutureProvider.family<DetailData?, DetailTarget>((
  ref,
  target,
) async {
  final vod = ref.watch(vodRepositoryProvider);
  final progressRepository = ref.watch(progressRepositoryProvider);

  switch (target) {
    case MovieTarget(:final id):
      final movie = await vod.getMovie(id);
      if (movie == null) return null;
      final progress = await progressRepository.getProgress(
        PlayableKind.movie,
        id,
      );
      return DetailData(
        title: movie.title,
        metaChips: [
          if (movie.year != null) '${movie.year}',
          if (movie.duration != null) _runtime(movie.duration!),
          if (movie.genre != null && movie.genre!.isNotEmpty) movie.genre!,
          movie.language.label,
          if (movie.rating != null) '★ ${movie.rating!.toStringAsFixed(1)}',
        ],
        movie: movie,
        plot: movie.plot,
        artworkUrl: movie.posterUrl,
        progress: progress,
      );

    case SeriesTarget(:final id):
      final series = await vod.getSeriesWithEpisodes(id);
      if (series == null) return null;

      // Surface the most recently watched episode of this series, so the
      // header button can say "Reanudar T2 · E3" instead of just "Reproducir".
      final resumable = await progressRepository.watchContinueWatching(
        limit: 60,
      ).first;
      final progress = resumable
          .where((p) => p.kind == PlayableKind.episode && p.seriesId == id)
          .firstOrNull;

      return DetailData(
        title: series.title,
        metaChips: [
          if (series.year != null) '${series.year}',
          if (series.seasonCount > 0) '${series.seasonCount} temporadas',
          if (series.episodeCount > 0) '${series.episodeCount} capítulos',
          if (series.genre != null && series.genre!.isNotEmpty) series.genre!,
          series.language.label,
          if (series.rating != null) '★ ${series.rating!.toStringAsFixed(1)}',
        ],
        series: series,
        plot: series.plot,
        artworkUrl: series.posterUrl,
        progress: progress,
      );
  }
});

String _runtime(Duration duration) {
  final hours = duration.inHours;
  final minutes = duration.inMinutes.remainder(60);
  if (hours == 0) return '$minutes min';
  return '${hours}h ${minutes.toString().padLeft(2, '0')}m';
}
