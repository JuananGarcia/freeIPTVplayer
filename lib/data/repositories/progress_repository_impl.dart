import 'package:drift/drift.dart';

import '../../domain/entities/playable_media.dart';
import '../../domain/entities/progress_entity.dart';
import '../../domain/repositories/progress_repository.dart';
import '../local/database.dart';
import '../mappers/entity_mappers.dart';

class ProgressRepositoryImpl implements ProgressRepository {
  ProgressRepositoryImpl(this._db);

  final AppDatabase _db;

  @override
  Stream<List<ProgressEntity>> watchContinueWatching({int limit = 20}) {
    final statement = _db.select(_db.progressEntries)
      ..where((p) => p.durationSeconds.isBiggerThanValue(0))
      ..orderBy([(p) => OrderingTerm.desc(p.updatedAt)])
      // Over-fetch, because the resumable band is applied in Dart where the
      // fraction rules live.
      ..limit(limit * 3);

    return statement.watch().map(
      (rows) => [
        for (final row in rows)
          if (row.toEntity().isResumable) row.toEntity(),
      ].take(limit).toList(),
    );
  }

  @override
  Future<ProgressEntity?> getProgress(PlayableKind kind, int itemId) async {
    final row =
        await (_db.select(_db.progressEntries)..where(
              (p) => p.kind.equals(kind.name) & p.itemId.equals(itemId),
            ))
            .getSingleOrNull();
    return row?.toEntity();
  }

  @override
  Future<void> saveProgress({
    required PlayableMedia media,
    required Duration position,
    required Duration duration,
  }) async {
    // Live streams have no resume point worth keeping.
    if (media.isLive || media.kind == PlayableKind.channel) return;
    if (duration <= Duration.zero) return;

    final genre = await _genreFor(media);

    final row = ProgressEntriesCompanion.insert(
      kind: media.kind.name,
      itemId: media.itemId,
      title: media.title,
      subtitle: Value(media.subtitle),
      positionSeconds: position.inSeconds,
      durationSeconds: duration.inSeconds,
      updatedAt: DateTime.now(),
      artworkUrl: Value(media.artworkUrl),
      streamUrl: Value(media.url),
      seriesId: Value(media.seriesId),
      genre: Value(genre),
    );

    // The upsert must target the (kind, itemId) unique key, not the primary
    // key: `insertOnConflictUpdate` would only watch `id`, which is never in
    // conflict on an insert, so a second save would hit the unique index and
    // throw instead of updating.
    await _db
        .into(_db.progressEntries)
        .insert(
          row,
          onConflict: DoUpdate(
            (_) => row,
            target: [_db.progressEntries.kind, _db.progressEntries.itemId],
          ),
        );
  }

  @override
  Future<void> clearProgress(PlayableKind kind, int itemId) async {
    await (_db.delete(_db.progressEntries)
          ..where((p) => p.kind.equals(kind.name) & p.itemId.equals(itemId)))
        .go();
  }

  @override
  Future<void> clearAll() => _db.delete(_db.progressEntries).go();

  /// Denormalises the genre onto the progress row so recommendations are a
  /// single grouped query instead of a join against two VOD tables.
  Future<String?> _genreFor(PlayableMedia media) async {
    switch (media.kind) {
      case PlayableKind.movie:
        final row = await (_db.select(
          _db.movies,
        )..where((m) => m.id.equals(media.itemId))).getSingleOrNull();
        return row?.genre;
      case PlayableKind.episode:
        final seriesId = media.seriesId;
        if (seriesId == null) return null;
        final row = await (_db.select(
          _db.seriesTable,
        )..where((s) => s.id.equals(seriesId))).getSingleOrNull();
        return row?.genre;
      case PlayableKind.channel:
        return null;
    }
  }
}
