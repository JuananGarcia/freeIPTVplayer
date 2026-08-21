import '../entities/playable_media.dart';
import '../entities/progress_entity.dart';

abstract interface class ProgressRepository {
  /// Resumable rows, most recently watched first — backs "Continuar viendo".
  Stream<List<ProgressEntity>> watchContinueWatching({int limit = 20});

  /// Stored position for one item, or null if it has never been played.
  Future<ProgressEntity?> getProgress(PlayableKind kind, int itemId);

  /// Upserts the position for [media].
  ///
  /// Live channels are ignored: they have no meaningful resume point.
  Future<void> saveProgress({
    required PlayableMedia media,
    required Duration position,
    required Duration duration,
  });

  /// Drops a single row (user chose "remove from Continue watching").
  Future<void> clearProgress(PlayableKind kind, int itemId);

  Future<void> clearAll();
}
