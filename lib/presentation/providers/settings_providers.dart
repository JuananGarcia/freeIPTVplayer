import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/repositories/settings_repository_impl.dart';
import '../../domain/entities/media_language.dart';
import '../../domain/repositories/settings_repository.dart';
import 'repository_providers.dart';

final settingsRepositoryProvider = Provider<SettingsRepository>(
  (ref) => SettingsRepositoryImpl(ref.watch(databaseProvider)),
);

/// Preferences as they stood when the app started.
///
/// `main()` reads them from the database before the first frame and overrides
/// this provider, so the app opens straight onto the stored playlist instead
/// of flashing "all lists" first.
///
/// The default is the empty [AppSettings] — the correct state for a fresh
/// install, and a sane one for tests and previews that do not care about
/// persistence. Anything that writes goes through [SettingsNotifier], which
/// always persists, so an un-overridden scope loses nothing.
final bootstrappedSettingsProvider = Provider<AppSettings>(
  (ref) => const AppSettings(),
);

/// Live preferences. Seeded from the bootstrap value, written through to the
/// database on every change.
class SettingsNotifier extends Notifier<AppSettings> {
  @override
  AppSettings build() => ref.watch(bootstrappedSettingsProvider);

  SettingsRepository get _repository => ref.read(settingsRepositoryProvider);

  Future<void> setActivePlaylist(int? playlistId) async {
    state = playlistId == null
        ? state.copyWith(clearActivePlaylist: true)
        : state.copyWith(activePlaylistId: playlistId);
    await _repository.setActivePlaylistId(playlistId);
  }

  Future<void> setPreferredContentLanguage(MediaLanguage? language) async {
    state = language == null
        ? state.copyWith(clearContentLanguage: true)
        : state.copyWith(preferredContentLanguage: language);
    await _repository.setPreferredContentLanguage(language);
  }

  Future<void> setPreferredAudioLanguage(MediaLanguage? language) async {
    state = language == null
        ? state.copyWith(clearAudioLanguage: true)
        : state.copyWith(preferredAudioLanguage: language);
    await _repository.setPreferredAudioLanguage(language);
  }

  Future<void> setPreferredSubtitleLanguage(MediaLanguage? language) async {
    state = language == null
        ? state.copyWith(clearSubtitleLanguage: true)
        : state.copyWith(preferredSubtitleLanguage: language);
    await _repository.setPreferredSubtitleLanguage(language);
  }

  Future<void> setSubtitlesEnabled({required bool enabled}) async {
    state = state.copyWith(subtitlesEnabled: enabled);
    await _repository.setSubtitlesEnabled(enabled: enabled);
  }

  Future<void> setAutoPlayNextEpisode({required bool enabled}) async {
    state = state.copyWith(autoPlayNextEpisode: enabled);
    await _repository.setAutoPlayNextEpisode(enabled: enabled);
  }

  /// Falls back to "all lists" when the stored playlist no longer exists.
  Future<void> forgetPlaylist(int playlistId) async {
    if (state.activePlaylistId != playlistId) return;
    await setActivePlaylist(null);
  }
}

final settingsProvider = NotifierProvider<SettingsNotifier, AppSettings>(
  SettingsNotifier.new,
);
