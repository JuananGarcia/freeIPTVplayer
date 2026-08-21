import 'package:drift/drift.dart';

import '../../domain/entities/media_language.dart';
import '../../domain/entities/movie_entity.dart';
import '../../domain/entities/series_entity.dart';
import '../../domain/repositories/vod_repository.dart';
import '../local/database.dart';
import '../mappers/entity_mappers.dart';
import '../services/category_classifier.dart';

class VodRepositoryImpl implements VodRepository {
  VodRepositoryImpl(this._db);

  final AppDatabase _db;

  /// How many titles a carousel row holds before it stops being scrollable
  /// in any useful way.
  static const int _rowLimit = 20;

  @override
  Stream<List<MovieEntity>> watchMovies({
    int? playlistId,
    String? genre,
    MediaLanguage? language,
    String? search,
    MediaLanguage? preferredLanguage,
    int limit = 200,
  }) {
    final statement = _db.select(_db.movies)
      ..orderBy([
        if (preferredLanguage != null)
          (m) => OrderingTerm.desc(m.language.equals(preferredLanguage.name)),
        (m) => OrderingTerm.desc(m.addedAt),
      ])
      ..limit(limit);

    if (playlistId != null) {
      statement.where((m) => m.playlistId.equals(playlistId));
    }
    if (genre != null) statement.where((m) => m.genre.equals(genre));
    if (language != null) {
      statement.where((m) => m.language.equals(language.name));
    }
    _applySearch(search, (needle) {
      statement.where((m) => m.searchIndex.contains(needle));
    });

    return statement.watch().map((rows) => [for (final r in rows) r.toEntity()]);
  }

  @override
  Stream<List<SeriesEntity>> watchSeries({
    int? playlistId,
    String? genre,
    MediaLanguage? language,
    String? search,
    MediaLanguage? preferredLanguage,
    int limit = 200,
  }) {
    final statement = _db.select(_db.seriesTable)
      ..orderBy([
        if (preferredLanguage != null)
          (s) => OrderingTerm.desc(s.language.equals(preferredLanguage.name)),
        (s) => OrderingTerm.desc(s.addedAt),
      ])
      ..limit(limit);

    if (playlistId != null) {
      statement.where((s) => s.playlistId.equals(playlistId));
    }
    if (genre != null) statement.where((s) => s.genre.equals(genre));
    if (language != null) {
      statement.where((s) => s.language.equals(language.name));
    }
    _applySearch(search, (needle) {
      statement.where((s) => s.searchIndex.contains(needle));
    });

    // Season counts are needed for the "T3 · 8 episodios" label, so they are
    // resolved in one grouped query rather than N per-series queries.
    return statement.watch().asyncMap(_attachSeasonSummaries);
  }

  @override
  Future<MovieEntity?> getMovie(int id) async {
    final row = await (_db.select(
      _db.movies,
    )..where((m) => m.id.equals(id))).getSingleOrNull();
    return row?.toEntity();
  }

  @override
  Future<SeriesEntity?> getSeriesWithEpisodes(int id) async {
    final row = await (_db.select(
      _db.seriesTable,
    )..where((s) => s.id.equals(id))).getSingleOrNull();
    if (row == null) return null;

    final episodeRows =
        await (_db.select(_db.episodes)
              ..where((e) => e.seriesId.equals(id))
              ..orderBy([
                (e) => OrderingTerm.asc(e.seasonNumber),
                (e) => OrderingTerm.asc(e.episodeNumber),
              ]))
            .get();

    return row.toEntity(
      seasons: groupEpisodesIntoSeasons([
        for (final episode in episodeRows) episode.toEntity(),
      ]),
    );
  }

  @override
  Future<EpisodeEntity?> getEpisode(int id) async {
    final row = await (_db.select(
      _db.episodes,
    )..where((e) => e.id.equals(id))).getSingleOrNull();
    return row?.toEntity();
  }

  @override
  Future<List<String>> getGenres({int? playlistId}) async {
    final where = playlistId == null ? '' : 'WHERE playlist_id = ?';
    final variables = playlistId == null
        ? <Variable<Object>>[]
        : [Variable.withInt(playlistId)];

    final rows = await _db
        .customSelect(
          '''
          SELECT genre, SUM(n) AS total FROM (
            SELECT genre, COUNT(*) AS n FROM movies $where GROUP BY genre
            UNION ALL
            SELECT genre, COUNT(*) AS n FROM series $where GROUP BY genre
          )
          WHERE genre IS NOT NULL AND genre != ''
          GROUP BY genre
          ORDER BY total DESC
          ''',
          variables: [...variables, ...variables],
        )
        .get();

    return [for (final row in rows) row.read<String>('genre')];
  }

  @override
  Stream<List<VodRow>> watchVodRows({
    int? playlistId,
    MediaLanguage? preferredLanguage,
  }) {
    // Recompute whenever the VOD tables are written to.
    //
    // Deliberately NOT `select(movies).watch()`: that materialises every one
    // of a provider's tens of thousands of movie rows into Dart objects on
    // each change, only to throw them away and re-query. `tableUpdates`
    // delivers the same signal while reading nothing.
    return _vodChanges()
        .asyncMap((_) => _buildRows(playlistId, preferredLanguage))
        .distinct(_sameRowShape);
  }

  @override
  Future<VodRow> getRecommendations({
    int? playlistId,
    MediaLanguage? preferredLanguage,
    int limit = 12,
  }) async {
    // Genres the user actually watched, most recent first.
    final watched = await _db
        .customSelect(
          '''
          SELECT genre, COUNT(*) AS n FROM progress_entries
          WHERE genre IS NOT NULL AND genre != '' AND kind != 'channel'
          GROUP BY genre ORDER BY n DESC, MAX(updated_at) DESC LIMIT 3
          ''',
        )
        .get();

    final genres = [for (final row in watched) row.read<String>('genre')];

    if (genres.isEmpty) {
      // No history yet — the design's fallback is simply the newest arrivals.
      final movies = await _latestMovies(playlistId, limit, preferredLanguage);
      final series = await _latestSeries(playlistId, limit ~/ 2, preferredLanguage);
      return VodRow(
        title: 'Recién añadido',
        subtitle: 'Lo último que ha entrado en tu biblioteca',
        movies: movies,
        series: series,
      );
    }

    final movieStatement = _db.select(_db.movies)
      ..where((m) => m.genre.isIn(genres))
      ..orderBy([(m) => OrderingTerm.desc(m.addedAt)])
      ..limit(limit);
    if (playlistId != null) {
      movieStatement.where((m) => m.playlistId.equals(playlistId));
    }

    final seriesStatement = _db.select(_db.seriesTable)
      ..where((s) => s.genre.isIn(genres))
      ..orderBy([(s) => OrderingTerm.desc(s.addedAt)])
      ..limit(limit ~/ 2);
    if (playlistId != null) {
      seriesStatement.where((s) => s.playlistId.equals(playlistId));
    }

    final movies = [for (final r in await movieStatement.get()) r.toEntity()];
    final series = await _attachSeasonSummaries(await seriesStatement.get());

    if (movies.isEmpty && series.isEmpty) {
      return VodRow(
        title: 'Recién añadido',
        movies: await _latestMovies(playlistId, limit, preferredLanguage),
        series: const [],
      );
    }

    return VodRow(
      title: 'Porque viste ${genres.first}',
      subtitle: 'Recomendado a partir de lo que has estado viendo',
      movies: movies,
      series: series,
    );
  }

  @override
  Future<void> setMovieFavorite(int movieId, {required bool isFavorite}) async {
    await (_db.update(_db.movies)..where((m) => m.id.equals(movieId)))
        .write(MoviesCompanion(isFavorite: Value(isFavorite)));
  }

  @override
  Future<void> setSeriesFavorite(
    int seriesId, {
    required bool isFavorite,
  }) async {
    await (_db.update(_db.seriesTable)..where((s) => s.id.equals(seriesId)))
        .write(SeriesTableCompanion(isFavorite: Value(isFavorite)));
  }

  // --- Internals ----------------------------------------------------------

  /// Fires once immediately, then on every write to the VOD tables.
  ///
  /// `tableUpdates` only reports subsequent changes, so the leading event is
  /// what makes the first frame render.
  Stream<void> _vodChanges() async* {
    yield null;
    yield* _db.tableUpdates(
      TableUpdateQuery.onAllTables([_db.movies, _db.seriesTable]),
    );
  }

  Future<List<VodRow>> _buildRows(
    int? playlistId,
    MediaLanguage? preferredLanguage,
  ) async {
    final rows = <VodRow>[];

    final recommendations = await getRecommendations(
      playlistId: playlistId,
      preferredLanguage: preferredLanguage,
    );
    if (!recommendations.isEmpty) rows.add(recommendations);

    final newMovies = await _latestMovies(playlistId, _rowLimit, preferredLanguage);
    if (newMovies.isNotEmpty) {
      rows.add(
        VodRow(
          title: 'Estrenos de la semana',
          movies: newMovies,
          series: const [],
        ),
      );
    }

    final newSeries = await _latestSeries(playlistId, _rowLimit, preferredLanguage);
    if (newSeries.isNotEmpty) {
      rows.add(
        VodRow(
          title: 'Series que arrasan',
          movies: const [],
          series: newSeries,
        ),
      );
    }

    // One row per genre, largest first, so the screen fills out like the
    // design's stacked carousels.
    final genres = await getGenres(playlistId: playlistId);
    for (final genre in genres.take(6)) {
      final movieStatement = _db.select(_db.movies)
        ..where((m) => m.genre.equals(genre))
        ..orderBy([(m) => OrderingTerm.desc(m.addedAt)])
        ..limit(_rowLimit);
      if (playlistId != null) {
        movieStatement.where((m) => m.playlistId.equals(playlistId));
      }
      final movies = [for (final r in await movieStatement.get()) r.toEntity()];
      if (movies.length < 3) continue;
      rows.add(VodRow(title: genre, movies: movies, series: const []));
    }

    return rows;
  }

  Future<List<MovieEntity>> _latestMovies(
    int? playlistId,
    int limit, [
    MediaLanguage? preferredLanguage,
  ]) async {
    final statement = _db.select(_db.movies)
      ..orderBy([
        if (preferredLanguage != null)
          (m) => OrderingTerm.desc(m.language.equals(preferredLanguage.name)),
        (m) => OrderingTerm.desc(m.addedAt),
        (m) => OrderingTerm.desc(m.id),
      ])
      ..limit(limit);
    if (playlistId != null) {
      statement.where((m) => m.playlistId.equals(playlistId));
    }
    return [for (final row in await statement.get()) row.toEntity()];
  }

  Future<List<SeriesEntity>> _latestSeries(
    int? playlistId,
    int limit, [
    MediaLanguage? preferredLanguage,
  ]) async {
    final statement = _db.select(_db.seriesTable)
      ..orderBy([
        if (preferredLanguage != null)
          (s) => OrderingTerm.desc(s.language.equals(preferredLanguage.name)),
        (s) => OrderingTerm.desc(s.addedAt),
        (s) => OrderingTerm.desc(s.id),
      ])
      ..limit(limit);
    if (playlistId != null) {
      statement.where((s) => s.playlistId.equals(playlistId));
    }
    return _attachSeasonSummaries(await statement.get());
  }

  /// Fills each series with empty-episode seasons so `seasonCount` /
  /// `episodeCount` are correct in list views, without loading every episode.
  Future<List<SeriesEntity>> _attachSeasonSummaries(
    List<SeriesRow> rows,
  ) async {
    if (rows.isEmpty) return const [];

    final ids = [for (final row in rows) row.id];
    final summary = await _db
        .customSelect(
          'SELECT series_id, season_number, COUNT(*) AS n FROM episodes '
          'WHERE series_id IN (${List.filled(ids.length, '?').join(',')}) '
          'GROUP BY series_id, season_number ORDER BY season_number',
          variables: [for (final id in ids) Variable.withInt(id)],
        )
        .get();

    final bySeries = <int, List<SeasonEntity>>{};
    for (final row in summary) {
      final seriesId = row.read<int>('series_id');
      final seasonNumber = row.read<int>('season_number');
      final count = row.read<int>('n');
      bySeries
          .putIfAbsent(seriesId, () => [])
          .add(
            SeasonEntity.summary(
              seasonNumber: seasonNumber,
              episodeCount: count,
            ),
          );
    }

    return [
      for (final row in rows) row.toEntity(seasons: bySeries[row.id] ?? const []),
    ];
  }

  static void _applySearch(String? search, void Function(String) apply) {
    final trimmed = search?.trim();
    if (trimmed == null || trimmed.isEmpty) return;
    final needle = CategoryClassifier.normalize(trimmed);
    if (needle.isNotEmpty) apply(needle);
  }

  /// Cheap structural comparison so the stream does not re-emit identical
  /// row sets when an unrelated column changes.
  static bool _sameRowShape(List<VodRow> a, List<VodRow> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i].title != b[i].title || a[i].length != b[i].length) return false;
    }
    return true;
  }
}
