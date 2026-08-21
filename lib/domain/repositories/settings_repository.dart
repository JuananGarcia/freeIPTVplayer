import '../entities/media_language.dart';

/// User preferences that outlive a session.
///
/// Kept deliberately small and typed: this is not a general key/value bag for
/// the UI to scribble in, it is the set of choices the app promises to
/// remember.
class AppSettings {
  const AppSettings({
    this.activePlaylistId,
    this.preferredContentLanguage,
    this.preferredAudioLanguage,
    this.preferredSubtitleLanguage,
    this.subtitlesEnabled = false,
    this.autoPlayNextEpisode = true,
  });

  /// Playlist the whole app is scoped to. `null` means "every list at once".
  final int? activePlaylistId;

  /// Language the user mostly watches in.
  ///
  /// This does not filter anything away — it reorders. Channels, films and
  /// series in this language are surfaced first everywhere, which is what a
  /// bilingual user of a 20 000-entry provider list actually needs.
  final MediaLanguage? preferredContentLanguage;

  /// Audio track auto-selected when a title offers several languages.
  final MediaLanguage? preferredAudioLanguage;

  /// Subtitle track auto-selected when [subtitlesEnabled].
  final MediaLanguage? preferredSubtitleLanguage;

  final bool subtitlesEnabled;

  final bool autoPlayNextEpisode;

  AppSettings copyWith({
    int? activePlaylistId,
    MediaLanguage? preferredContentLanguage,
    MediaLanguage? preferredAudioLanguage,
    MediaLanguage? preferredSubtitleLanguage,
    bool? subtitlesEnabled,
    bool? autoPlayNextEpisode,
    bool clearActivePlaylist = false,
    bool clearContentLanguage = false,
    bool clearAudioLanguage = false,
    bool clearSubtitleLanguage = false,
  }) => AppSettings(
    activePlaylistId: clearActivePlaylist
        ? null
        : (activePlaylistId ?? this.activePlaylistId),
    preferredContentLanguage: clearContentLanguage
        ? null
        : (preferredContentLanguage ?? this.preferredContentLanguage),
    preferredAudioLanguage: clearAudioLanguage
        ? null
        : (preferredAudioLanguage ?? this.preferredAudioLanguage),
    preferredSubtitleLanguage: clearSubtitleLanguage
        ? null
        : (preferredSubtitleLanguage ?? this.preferredSubtitleLanguage),
    subtitlesEnabled: subtitlesEnabled ?? this.subtitlesEnabled,
    autoPlayNextEpisode: autoPlayNextEpisode ?? this.autoPlayNextEpisode,
  );
}

abstract interface class SettingsRepository {
  /// Reads every stored preference in one go, for app start-up.
  Future<AppSettings> load();

  Future<void> setActivePlaylistId(int? playlistId);

  Future<void> setPreferredContentLanguage(MediaLanguage? language);

  Future<void> setPreferredAudioLanguage(MediaLanguage? language);

  Future<void> setPreferredSubtitleLanguage(MediaLanguage? language);

  Future<void> setSubtitlesEnabled({required bool enabled});

  Future<void> setAutoPlayNextEpisode({required bool enabled});
}
