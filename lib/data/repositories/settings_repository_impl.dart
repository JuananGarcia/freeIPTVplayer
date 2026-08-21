
import '../../domain/entities/media_language.dart';
import '../../domain/repositories/settings_repository.dart';
import '../local/database.dart';

/// Stores preferences as rows in the `settings` key/value table.
///
/// Values are plain strings so the schema never has to change when a new
/// preference appears; the typing lives in [AppSettings].
class SettingsRepositoryImpl implements SettingsRepository {
  SettingsRepositoryImpl(this._db);

  final AppDatabase _db;

  static const _activePlaylist = 'active_playlist_id';
  static const _contentLanguage = 'preferred_content_language';
  static const _audioLanguage = 'preferred_audio_language';
  static const _subtitleLanguage = 'preferred_subtitle_language';
  static const _subtitlesEnabled = 'subtitles_enabled';
  static const _autoPlayNext = 'auto_play_next_episode';

  @override
  Future<AppSettings> load() async {
    final rows = await _db.select(_db.settings).get();
    final map = {for (final row in rows) row.key: row.value};

    return AppSettings(
      activePlaylistId: int.tryParse(map[_activePlaylist] ?? ''),
      preferredContentLanguage: _language(map[_contentLanguage]),
      preferredAudioLanguage: _language(map[_audioLanguage]),
      preferredSubtitleLanguage: _language(map[_subtitleLanguage]),
      subtitlesEnabled: map[_subtitlesEnabled] == 'true',
      // Defaults to on, so an absent row must not read as false.
      autoPlayNextEpisode: map[_autoPlayNext] != 'false',
    );
  }

  @override
  Future<void> setActivePlaylistId(int? playlistId) =>
      _write(_activePlaylist, playlistId?.toString());

  @override
  Future<void> setPreferredContentLanguage(MediaLanguage? language) =>
      _write(_contentLanguage, language?.name);

  @override
  Future<void> setPreferredAudioLanguage(MediaLanguage? language) =>
      _write(_audioLanguage, language?.name);

  @override
  Future<void> setPreferredSubtitleLanguage(MediaLanguage? language) =>
      _write(_subtitleLanguage, language?.name);

  @override
  Future<void> setSubtitlesEnabled({required bool enabled}) =>
      _write(_subtitlesEnabled, '$enabled');

  @override
  Future<void> setAutoPlayNextEpisode({required bool enabled}) =>
      _write(_autoPlayNext, '$enabled');

  /// Writing null removes the row, so "unset" and "empty string" never blur.
  Future<void> _write(String key, String? value) async {
    if (value == null) {
      await (_db.delete(_db.settings)..where((s) => s.key.equals(key))).go();
      return;
    }
    await _db
        .into(_db.settings)
        .insertOnConflictUpdate(SettingsCompanion.insert(key: key, value: value));
  }

  static MediaLanguage? _language(String? name) {
    if (name == null) return null;
    for (final language in MediaLanguage.values) {
      if (language.name == name) return language;
    }
    return null;
  }
}
