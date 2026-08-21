import 'package:drift/drift.dart';

import '../../core/error/failures.dart';
import '../../domain/entities/media_category.dart';
import '../../domain/entities/playlist_entity.dart';
import '../../domain/repositories/playlist_repository.dart';
import '../local/database.dart';
import '../mappers/entity_mappers.dart';
import '../remote/playlist_source.dart';
import '../services/category_classifier.dart';
import '../services/m3u_parser_service.dart';

class PlaylistRepositoryImpl implements PlaylistRepository {
  PlaylistRepositoryImpl({
    required AppDatabase database,
    required PlaylistSource source,
    required M3uParserService parser,
  }) : _db = database,
       _source = source,
       _parser = parser;

  final AppDatabase _db;
  final PlaylistSource _source;
  final M3uParserService _parser;

  @override
  Stream<List<PlaylistEntity>> watchPlaylists() {
    final query = _db.select(_db.playlists)
      ..orderBy([(p) => OrderingTerm.desc(p.updatedAt)]);
    return query.watch().asyncMap(
      (rows) async => [for (final row in rows) await _withCounts(row)],
    );
  }

  @override
  Future<List<PlaylistEntity>> getPlaylists() async {
    final rows = await (_db.select(_db.playlists)
          ..orderBy([(p) => OrderingTerm.desc(p.updatedAt)]))
        .get();
    return [for (final row in rows) await _withCounts(row)];
  }

  @override
  Future<PlaylistEntity?> getPlaylist(int id) async {
    final row = await (_db.select(
      _db.playlists,
    )..where((p) => p.id.equals(id))).getSingleOrNull();
    if (row == null) return null;
    return _withCounts(row);
  }

  @override
  Future<PlaylistEntity> addPlaylist(PlaylistDraft draft) async {
    final name = draft.name.trim();
    if (name.isEmpty) {
      throw const ValidationFailure('Ponle un nombre a la lista.');
    }

    // Read and parse *before* creating the row, so a failed import leaves no
    // empty playlist behind.
    final content = await _readContent(
      sourceType: draft.sourceType,
      source: draft.source,
      rawContent: draft.rawContent,
    );
    final result = _parser.parse(content);

    final now = DateTime.now();
    final playlistId = await _db
        .into(_db.playlists)
        .insert(
          PlaylistsCompanion.insert(
            name: name,
            sourceType: draft.sourceType.name,
            source: Value(draft.source),
            rawContent: Value(
              draft.sourceType == PlaylistSourceType.text
                  ? draft.rawContent
                  : null,
            ),
            createdAt: now,
            updatedAt: now,
            malformedCount: Value(result.malformedLines),
          ),
        );

    await _persistEntries(playlistId: playlistId, result: result, addedAt: now);

    final entity = await getPlaylist(playlistId);
    return entity!;
  }

  @override
  Future<PlaylistEntity> refreshPlaylist(int id) async {
    final row = await (_db.select(
      _db.playlists,
    )..where((p) => p.id.equals(id))).getSingleOrNull();
    if (row == null) {
      throw const ValidationFailure('Esa lista ya no existe.');
    }

    final sourceType = PlaylistSourceType.fromName(row.sourceType);
    if (!sourceType.isRefreshable) {
      throw const ValidationFailure(
        'Las listas pegadas como texto no se pueden actualizar. '
        'Vuelve a pegar el contenido para reemplazarla.',
      );
    }

    try {
      final content = await _readContent(
        sourceType: sourceType,
        source: row.source,
        rawContent: row.rawContent,
      );
      final result = _parser.parse(content);
      final now = DateTime.now();

      await _db.transaction(() async {
        // Replacing contents wholesale is simpler and faster than diffing,
        // and cascade deletes keep orphans impossible.
        await (_db.delete(
          _db.channels,
        )..where((c) => c.playlistId.equals(id))).go();
        await (_db.delete(
          _db.movies,
        )..where((m) => m.playlistId.equals(id))).go();
        await (_db.delete(
          _db.seriesTable,
        )..where((s) => s.playlistId.equals(id))).go();

        await _persistEntries(playlistId: id, result: result, addedAt: now);

        await (_db.update(_db.playlists)..where((p) => p.id.equals(id))).write(
          PlaylistsCompanion(
            updatedAt: Value(now),
            lastError: const Value(null),
            malformedCount: Value(result.malformedLines),
          ),
        );
      });
    } on Failure catch (failure) {
      // Record the failure but keep the previous contents playable.
      await (_db.update(_db.playlists)..where((p) => p.id.equals(id))).write(
        PlaylistsCompanion(lastError: Value(failure.message)),
      );
      rethrow;
    }

    final entity = await getPlaylist(id);
    return entity!;
  }

  @override
  Future<void> renamePlaylist(int id, String name) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      throw const ValidationFailure('El nombre no puede estar vacío.');
    }
    await (_db.update(
      _db.playlists,
    )..where((p) => p.id.equals(id))).write(PlaylistsCompanion(name: Value(trimmed)));
  }

  @override
  Future<void> deletePlaylist(int id) async {
    await _db.transaction(() async {
      // Progress rows are not foreign-keyed to a playlist (they outlive
      // re-imports by design), so clear the ones pointing at this list.
      final channelIds = await _idsOf(_db.channels.id, _db.channels.playlistId, id);
      final movieIds = await _idsOf(_db.movies.id, _db.movies.playlistId, id);
      final seriesIds = await _idsOf(
        _db.seriesTable.id,
        _db.seriesTable.playlistId,
        id,
      );
      final episodeIds = seriesIds.isEmpty
          ? <int>[]
          : (await (_db.select(_db.episodes)
                  ..where((e) => e.seriesId.isIn(seriesIds)))
                .get())
                .map((e) => e.id)
                .toList();

      await _deleteProgress('channel', channelIds);
      await _deleteProgress('movie', movieIds);
      await _deleteProgress('episode', episodeIds);

      await (_db.delete(_db.playlists)..where((p) => p.id.equals(id))).go();
    });
  }

  // --- Internals ----------------------------------------------------------

  Future<String> _readContent({
    required PlaylistSourceType sourceType,
    required String source,
    String? rawContent,
  }) async => switch (sourceType) {
    PlaylistSourceType.url => await _source.fetchFromUrl(source),
    PlaylistSourceType.file => await _source.readFromFile(source),
    PlaylistSourceType.text =>
      rawContent ??
          (throw const ParseFailure.empty()),
  };

  /// Inserts channels, movies and series in batches.
  ///
  /// Batched inserts matter: a 100k-entry list takes minutes row-by-row and
  /// a couple of seconds batched.
  Future<void> _persistEntries({
    required int playlistId,
    required M3uParseResult result,
    required DateTime addedAt,
  }) async {
    await _db.batch((batch) {
      batch.insertAll(_db.channels, [
        for (final entry in result.channels)
          ChannelsCompanion.insert(
            playlistId: playlistId,
            name: entry.title,
            url: entry.url,
            category: entry.category.name,
            language: entry.language.name,
            quality: entry.quality.name,
            tvgId: Value(entry.tvgId),
            tvgName: Value(entry.tvgName),
            logoUrl: Value(entry.logoUrl),
            groupTitle: Value(entry.groupTitle),
            headersJson: Value(encodeHeaders(entry.headers)),
            sortIndex: Value(entry.sortIndex),
            searchIndex: Value(
              CategoryClassifier.normalize(
                '${entry.title} ${entry.groupTitle ?? ''}',
              ),
            ),
          ),
      ]);

      batch.insertAll(_db.movies, [
        for (final entry in result.movies)
          MoviesCompanion.insert(
            playlistId: playlistId,
            title: entry.title,
            url: entry.url,
            language: entry.language.name,
            posterUrl: Value(entry.logoUrl),
            genre: Value(_genreOf(entry)),
            year: Value(entry.year),
            durationSeconds: Value(entry.duration?.inSeconds),
            groupTitle: Value(entry.groupTitle),
            headersJson: Value(encodeHeaders(entry.headers)),
            addedAt: addedAt,
            searchIndex: Value(
              CategoryClassifier.normalize(
                '${entry.title} ${entry.groupTitle ?? ''}',
              ),
            ),
          ),
      ]);
    });

    await _persistSeries(
      playlistId: playlistId,
      episodes: result.episodes.toList(),
      addedAt: addedAt,
    );
  }

  /// Folds flat episode entries into `series → season → episode`.
  ///
  /// Series are keyed by their parsed title within the playlist; the first
  /// episode encountered supplies the poster and genre for the series header.
  Future<void> _persistSeries({
    required int playlistId,
    required List<ParsedEntry> episodes,
    required DateTime addedAt,
  }) async {
    if (episodes.isEmpty) return;

    final byTitle = <String, List<ParsedEntry>>{};
    for (final entry in episodes) {
      final key = (entry.seriesTitle ?? entry.title).trim();
      if (key.isEmpty) continue;
      byTitle.putIfAbsent(key, () => []).add(entry);
    }

    for (final MapEntry(key: title, value: group) in byTitle.entries) {
      final head = group.first;
      final seriesId = await _db
          .into(_db.seriesTable)
          .insert(
            SeriesTableCompanion.insert(
              playlistId: playlistId,
              title: title,
              language: head.language.name,
              posterUrl: Value(head.logoUrl),
              genre: Value(_genreOf(head)),
              year: Value(head.year),
              groupTitle: Value(head.groupTitle),
              addedAt: addedAt,
              searchIndex: Value(
                CategoryClassifier.normalize('$title ${head.groupTitle ?? ''}'),
              ),
            ),
            mode: InsertMode.insertOrIgnore,
          );

      // insertOrIgnore returns 0 when the unique key already existed.
      final resolvedId = seriesId != 0
          ? seriesId
          : (await (_db.select(_db.seriesTable)
                  ..where(
                    (s) =>
                        s.playlistId.equals(playlistId) & s.title.equals(title),
                  ))
                .getSingle())
                .id;

      await _db.batch((batch) {
        batch.insertAll(
          _db.episodes,
          [
            for (final entry in group)
              EpisodesCompanion.insert(
                seriesId: resolvedId,
                seasonNumber: entry.seasonNumber ?? 1,
                episodeNumber: entry.episodeNumber ?? 0,
                title: entry.episodeTitle ?? entry.title,
                url: entry.url,
                stillUrl: Value(entry.logoUrl),
                durationSeconds: Value(entry.duration?.inSeconds),
                headersJson: Value(encodeHeaders(entry.headers)),
              ),
          ],
          // Re-imports of the same episode should not duplicate rows.
          mode: InsertMode.insertOrIgnore,
        );
      });
    }
  }

  /// Uses the most specific part of `group-title` as the genre:
  /// "Cine · Thriller" → "Thriller", "Series | Drama" → "Drama".
  static String? _genreOf(ParsedEntry entry) {
    final group = entry.groupTitle;
    if (group == null || group.trim().isEmpty) {
      return entry.category == MediaCategory.other ? null : entry.category.label;
    }
    final parts = group
        .split(RegExp(r'[·\|/>»-]'))
        .map((p) => p.trim())
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return group.trim();
    return parts.last;
  }

  Future<PlaylistEntity> _withCounts(PlaylistRow row) async {
    final channels = await _countWhere(_db.channels.playlistId, row.id, 'channels');
    final movies = await _countWhere(_db.movies.playlistId, row.id, 'movies');
    final series = await _countWhere(
      _db.seriesTable.playlistId,
      row.id,
      'series',
    );
    return row.toEntity(
      channelCount: channels,
      movieCount: movies,
      seriesCount: series,
    );
  }

  Future<int> _countWhere(
    GeneratedColumn<int> column,
    int playlistId,
    String table,
  ) async {
    final result = await _db
        .customSelect(
          'SELECT COUNT(*) AS c FROM $table WHERE ${column.name} = ?',
          variables: [Variable.withInt(playlistId)],
        )
        .getSingle();
    return result.read<int>('c');
  }

  Future<List<int>> _idsOf(
    GeneratedColumn<int> idColumn,
    GeneratedColumn<int> playlistColumn,
    int playlistId,
  ) async {
    final table = idColumn.tableName;
    final rows = await _db
        .customSelect(
          'SELECT ${idColumn.name} AS id FROM $table '
          'WHERE ${playlistColumn.name} = ?',
          variables: [Variable.withInt(playlistId)],
        )
        .get();
    return [for (final row in rows) row.read<int>('id')];
  }

  Future<void> _deleteProgress(String kind, List<int> itemIds) async {
    if (itemIds.isEmpty) return;
    await (_db.delete(_db.progressEntries)
          ..where((p) => p.kind.equals(kind) & p.itemId.isIn(itemIds)))
        .go();
  }
}
