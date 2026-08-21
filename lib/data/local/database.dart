import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

import 'tables.dart';

part 'database.g.dart';

/// The app's single Drift database.
///
/// Indices matter here more than usual: provider playlists routinely carry
/// 50k–150k entries, and every list screen filters on
/// `(playlistId, category, language)`.
@DriftDatabase(
  tables: [
    Playlists,
    Channels,
    Movies,
    SeriesTable,
    Episodes,
    ProgressEntries,
    Settings,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase() : super(_open());

  /// In-memory instance for tests.
  AppDatabase.forTesting(super.executor);

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) async {
      await m.createAll();
      await _createIndices();
    },
    beforeOpen: (details) async {
      // Cascading deletes are off by default in SQLite.
      await customStatement('PRAGMA foreign_keys = ON');
    },
  );

  Future<void> _createIndices() async {
    const statements = [
      'CREATE INDEX IF NOT EXISTS idx_channels_playlist '
          'ON channels (playlist_id)',
      'CREATE INDEX IF NOT EXISTS idx_channels_filter '
          'ON channels (playlist_id, category, language, sort_index)',
      'CREATE INDEX IF NOT EXISTS idx_channels_favorite '
          'ON channels (is_favorite)',
      'CREATE INDEX IF NOT EXISTS idx_channels_search '
          'ON channels (search_index)',
      'CREATE INDEX IF NOT EXISTS idx_movies_playlist '
          'ON movies (playlist_id, added_at)',
      'CREATE INDEX IF NOT EXISTS idx_movies_genre ON movies (genre)',
      'CREATE INDEX IF NOT EXISTS idx_series_playlist '
          'ON series (playlist_id, added_at)',
      'CREATE INDEX IF NOT EXISTS idx_series_genre ON series (genre)',
      'CREATE INDEX IF NOT EXISTS idx_episodes_series '
          'ON episodes (series_id, season_number, episode_number)',
      'CREATE INDEX IF NOT EXISTS idx_progress_updated '
          'ON progress_entries (updated_at DESC)',
    ];
    for (final statement in statements) {
      await customStatement(statement);
    }
  }

  static QueryExecutor _open() => driftDatabase(name: 'free_iptv_player');
}
