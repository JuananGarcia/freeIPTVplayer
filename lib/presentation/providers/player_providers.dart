import 'dart:async';
import 'dart:developer' as developer;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:media_kit/media_kit.dart';

import '../../core/error/failures.dart';
import '../../core/platform/fullscreen_service.dart';
import '../../domain/entities/playable_media.dart';
import '../../domain/entities/progress_entity.dart';
import 'repository_providers.dart';
import 'settings_providers.dart';

/// Everything the player chrome needs to render one frame of state.
class PlayerState {
  const PlayerState({
    this.media,
    this.isPlaying = false,
    this.isBuffering = false,
    this.position = Duration.zero,
    this.duration = Duration.zero,
    this.volume = 100,
    this.controlsVisible = true,
    this.isFullscreen = false,
    this.failure,
    this.tracks = const PlayerTracks(),
  });

  /// Null when nothing has been opened yet.
  final PlayableMedia? media;

  final bool isPlaying;
  final bool isBuffering;
  final Duration position;

  /// Zero for live streams.
  final Duration duration;

  /// 0–100, matching media_kit's scale.
  final double volume;

  final bool controlsVisible;
  final bool isFullscreen;
  final Failure? failure;

  /// Audio and subtitle tracks the current media exposes.
  final PlayerTracks tracks;

  bool get hasMedia => media != null;

  bool get isLive => media?.isLive ?? false;

  bool get isSeekable => !isLive && duration > Duration.zero;

  double get progressFraction {
    if (duration <= Duration.zero) return 0;
    return (position.inMilliseconds / duration.inMilliseconds).clamp(0.0, 1.0);
  }

  Duration get remaining {
    final left = duration - position;
    return left.isNegative ? Duration.zero : left;
  }

  PlayerState copyWith({
    PlayableMedia? media,
    bool? isPlaying,
    bool? isBuffering,
    Duration? position,
    Duration? duration,
    double? volume,
    bool? controlsVisible,
    bool? isFullscreen,
    Failure? failure,
    PlayerTracks? tracks,
    bool clearFailure = false,
    bool clearMedia = false,
  }) => PlayerState(
    media: clearMedia ? null : (media ?? this.media),
    isPlaying: isPlaying ?? this.isPlaying,
    isBuffering: isBuffering ?? this.isBuffering,
    position: position ?? this.position,
    duration: duration ?? this.duration,
    volume: volume ?? this.volume,
    controlsVisible: controlsVisible ?? this.controlsVisible,
    isFullscreen: isFullscreen ?? this.isFullscreen,
    failure: clearFailure ? null : (failure ?? this.failure),
    tracks: tracks ?? this.tracks,
  );
}

/// The audio and subtitle tracks of the media currently open.
///
/// media_kit reports tracks only after the demuxer has read the headers, so
/// these lists start empty and fill in a moment after playback begins.
class PlayerTracks {
  const PlayerTracks({
    this.audio = const [],
    this.subtitle = const [],
    this.selectedAudioId,
    this.selectedSubtitleId,
  });

  final List<AudioTrack> audio;
  final List<SubtitleTrack> subtitle;

  final String? selectedAudioId;
  final String? selectedSubtitleId;

  /// Only worth showing a picker when there is a real choice.
  bool get hasAudioChoice => audio.length > 1;

  bool get hasSubtitleChoice => subtitle.isNotEmpty;

  bool get isEmpty => !hasAudioChoice && !hasSubtitleChoice;

  bool get subtitlesOff =>
      selectedSubtitleId == null || selectedSubtitleId == 'no';
}

/// Human label for a track, falling back through title, language and id.
String trackLabel(dynamic track) {
  final title = track.title as String?;
  final language = track.language as String?;
  final id = track.id as String;

  if (id == 'no') return 'Desactivados';
  if (id == 'auto') return 'Automático';

  final parts = <String>[
    if (title != null && title.trim().isNotEmpty) title.trim(),
    if (language != null && language.trim().isNotEmpty)
      language.trim().toUpperCase(),
  ];
  return parts.isEmpty ? 'Pista $id' : parts.join(' · ');
}

/// Owns the single [Player] instance and mirrors it into [PlayerState].
///
/// Progress is written on a throttle rather than on every tick: media_kit
/// emits position ~4×/s and a database write per tick would be wasteful.
class PlayerController extends Notifier<PlayerState> {
  late final Player _player;
  final List<StreamSubscription<dynamic>> _subscriptions = [];
  Timer? _controlsTimer;
  DateTime _lastPersist = DateTime.fromMillisecondsSinceEpoch(0);

  /// Guards [_applyPreferredTracks] so it runs once per opened media.
  bool _tracksApplied = false;

  /// Talks to the window manager (desktop) or the system bars (mobile).
  /// Read through a provider so tests can assert what the platform was told.
  FullscreenService get _fullscreen => ref.read(fullscreenServiceProvider);

  /// Pending decision on whether an engine error was actually fatal.
  Timer? _fatalErrorTimer;

  /// How long playback has to recover before an engine error is shown.
  static const _fatalErrorGrace = Duration(seconds: 3);

  /// Minimum gap between two progress writes.
  static const _persistInterval = Duration(seconds: 5);

  /// How long the controls stay up after the last input, matching the
  /// design's 2.6 s auto-hide.
  static const _controlsTimeout = Duration(milliseconds: 2600);

  Player get player => _player;

  @override
  PlayerState build() {
    _player = Player(
      configuration: const PlayerConfiguration(
        // Live IPTV benefits from a larger demuxer cache than the default.
        bufferSize: 32 * 1024 * 1024,
        title: 'Free IPTV Player',
      ),
    );

    _subscriptions.addAll([
      _player.stream.playing.listen((playing) {
        state = state.copyWith(isPlaying: playing);
        if (playing) {
          // Frames are arriving, so whatever the engine complained about was
          // not fatal after all.
          if (state.failure != null) state = state.copyWith(clearFailure: true);
          _restartControlsTimer();
        }
      }),
      _player.stream.buffering.listen(
        (buffering) => state = state.copyWith(isBuffering: buffering),
      ),
      _player.stream.position.listen(_onPosition),
      _player.stream.duration.listen(
        (duration) => state = state.copyWith(duration: duration),
      ),
      _player.stream.volume.listen(
        (volume) => state = state.copyWith(volume: volume),
      ),
      _player.stream.error.listen(_onEngineError),
      _player.stream.completed.listen((completed) {
        if (completed) _onCompleted();
      }),
      _player.stream.tracks.listen(_onTracks),
      _player.stream.track.listen((track) {
        state = state.copyWith(
          tracks: PlayerTracks(
            audio: state.tracks.audio,
            subtitle: state.tracks.subtitle,
            selectedAudioId: track.audio.id,
            selectedSubtitleId: track.subtitle.id,
          ),
        );
      }),
    ]);

    ref.onDispose(() {
      _controlsTimer?.cancel();
      _fatalErrorTimer?.cancel();
      for (final subscription in _subscriptions) {
        subscription.cancel();
      }
      _player.dispose();
    });

    return const PlayerState();
  }

  /// Opens [media], resuming from its stored position when there is one.
  Future<void> open(PlayableMedia media, {bool autoPlay = true}) async {
    _tracksApplied = false;
    _fatalErrorTimer?.cancel();
    _log('opening "${media.title}" (${media.url})');
    state = PlayerState(media: media, isBuffering: true, volume: state.volume);

    var startAt = media.startAt;
    if (!media.isLive && startAt == Duration.zero) {
      final stored = await ref
          .read(progressRepositoryProvider)
          .getProgress(media.kind, media.itemId);
      if (stored != null && stored.isResumable) startAt = stored.position;
    }

    try {
      await _player.open(
        Media(
          media.url,
          // Protected portals reject anything without their expected
          // User-Agent / Referer. The parser captures these from
          // #EXTVLCOPT and #EXTHTTP; this is where they finally matter.
          httpHeaders: media.headers.isEmpty ? null : media.headers,
        ),
        play: autoPlay,
      );
      if (startAt > Duration.zero) {
        await _player.seek(startAt);
      }
      _restartControlsTimer();
    } catch (error) {
      _log('open failed for "${media.title}": $error');
      state = state.copyWith(
        isBuffering: false,
        failure: PlaybackFailure(
          'No se pudo abrir «${media.title}». '
          'Comprueba que el enlace sigue activo.',
          error,
        ),
      );
    }
  }

  Future<void> togglePlay() async {
    _restartControlsTimer();
    await _player.playOrPause();
  }

  Future<void> seek(Duration position) async {
    if (!state.isSeekable) return;
    final clamped = position < Duration.zero
        ? Duration.zero
        : (position > state.duration ? state.duration : position);
    _restartControlsTimer();
    await _player.seek(clamped);
  }

  /// Relative seek, used by the arrow keys and the double-tap gesture.
  Future<void> skip(Duration delta) => seek(state.position + delta);

  Future<void> setVolume(double volume) async {
    _restartControlsTimer();
    await _player.setVolume(volume.clamp(0, 100));
  }

  Future<void> adjustVolume(double delta) =>
      setVolume(state.volume + delta);

  /// Enters or leaves fullscreen, *and tells the platform about it*.
  ///
  /// The state flag alone was the whole bug: it flipped, the button swapped
  /// its icon, and the window never moved. The platform call is awaited but
  /// the flag is set first, so the chrome reacts on the same frame as the
  /// keypress rather than after the window animation.
  Future<void> setFullscreen(bool value) async {
    if (state.isFullscreen == value) return;
    state = state.copyWith(isFullscreen: value, controlsVisible: true);
    _restartControlsTimer();
    await _fullscreen.setFullscreen(value);
  }

  Future<void> toggleFullscreen() => setFullscreen(!state.isFullscreen);

  /// Re-reads the platform's own idea of fullscreen and adopts it.
  ///
  /// On macOS the user can leave fullscreen with the green button, with
  /// Ctrl+Cmd+F or by swiping the Space away, none of which go through us.
  /// Without this the icon would sit there claiming we are still fullscreen.
  Future<void> syncFullscreenFromPlatform() async {
    final actual = await _fullscreen.isFullscreen();
    if (actual != state.isFullscreen) {
      state = state.copyWith(isFullscreen: actual);
    }
  }

  /// Any pointer or key input: bring the controls back and restart the timer.
  void wake() {
    if (!state.controlsVisible) {
      state = state.copyWith(controlsVisible: true);
    }
    _restartControlsTimer();
  }

  /// Immediately hides the controls (tap on the video surface).
  void hideControls() {
    _controlsTimer?.cancel();
    state = state.copyWith(controlsVisible: false);
  }

  /// Stops playback, persists the final position and clears the media.
  Future<void> close() async {
    await _persistProgress(force: true);
    _controlsTimer?.cancel();
    // Leaving the player must not leave the whole window stuck fullscreen.
    if (state.isFullscreen) await _fullscreen.setFullscreen(false);
    await _player.stop();
    state = PlayerState(volume: state.volume);
  }

  void clearFailure() => state = state.copyWith(clearFailure: true);

  /// Hands playback over to a TV: the local pipeline stops so the stream is
  /// not pulled twice, but the media stays loaded so returning is instant.
  Future<void> pauseForCast() async {
    await _persistProgress(force: true);
    if (state.isPlaying) await _player.pause();
    state = state.copyWith(controlsVisible: true);
    _controlsTimer?.cancel();
  }

  Future<void> selectAudioTrack(AudioTrack track) async {
    await _player.setAudioTrack(track);
    _restartControlsTimer();
  }

  Future<void> selectSubtitleTrack(SubtitleTrack track) async {
    await _player.setSubtitleTrack(track);
    _restartControlsTimer();
  }

  /// Turns subtitles off without having to hunt for the "no" pseudo-track.
  Future<void> disableSubtitles() =>
      selectSubtitleTrack(SubtitleTrack.no());

  /// Applies the user's saved language preferences to a freshly opened title.
  ///
  /// Runs once per media, when the track list first arrives. It matches on the
  /// track's `language` tag, which providers fill inconsistently — so a miss
  /// simply leaves the stream's own default alone.
  Future<void> _applyPreferredTracks() async {
    if (_tracksApplied) return;
    final tracks = state.tracks;
    if (tracks.audio.isEmpty && tracks.subtitle.isEmpty) return;
    _tracksApplied = true;

    final settings = ref.read(settingsProvider);

    final audioPreference = settings.preferredAudioLanguage;
    if (audioPreference != null && tracks.hasAudioChoice) {
      final match = _matchLanguage(tracks.audio, audioPreference.code);
      if (match != null) await _player.setAudioTrack(match);
    }

    if (settings.subtitlesEnabled) {
      final wanted = settings.preferredSubtitleLanguage;
      final match = wanted == null
          ? tracks.subtitle
                .where((t) => t.id != 'no' && t.id != 'auto')
                .firstOrNull
          : _matchLanguage(tracks.subtitle, wanted.code);
      if (match != null) await _player.setSubtitleTrack(match);
    }
  }

  /// Matches a two-letter code against libmpv's language tags, which may be
  /// `es`, `spa`, `es-ES` or a free-text title.
  static T? _matchLanguage<T>(List<T> tracks, String code) {
    final needle = code.toLowerCase();
    for (final track in tracks) {
      final language = ((track as dynamic).language as String?)?.toLowerCase();
      if (language == null) continue;
      // `es` should also match `es-ES` / `es-419`.
      if (language == needle || language.startsWith('$needle-')) return track;
    }
    // Three-letter ISO 639-2 fallback for the languages we offer.
    const iso3 = {
      'es': 'spa',
      'en': 'eng',
      'fr': 'fre',
      'pt': 'por',
      'it': 'ita',
      'de': 'ger',
      'ar': 'ara',
    };
    final alternate = iso3[needle];
    if (alternate == null) return null;
    for (final track in tracks) {
      final language = ((track as dynamic).language as String?)?.toLowerCase();
      if (language == alternate) return track;
    }
    return null;
  }

  void _onTracks(Tracks tracks) {
    state = state.copyWith(
      tracks: PlayerTracks(
        audio: tracks.audio,
        subtitle: tracks.subtitle,
        selectedAudioId: state.tracks.selectedAudioId,
        selectedSubtitleId: state.tracks.selectedSubtitleId,
      ),
    );
    unawaited(_applyPreferredTracks());
  }

  // --- Internals ----------------------------------------------------------

  /// Handles an error reported by the playback engine.
  ///
  /// libmpv reports plenty of non-fatal conditions on this channel — a
  /// dropped segment, an unsupported side-stream, a codec fallback. Showing a
  /// banner over video that is playing fine is worse than silence, so an
  /// error is only surfaced once it is clear playback did not survive it.
  void _onEngineError(String message) {
    final media = state.media;
    _log(
      'engine error while playing "${media?.title ?? 'nada'}": $message',
    );

    if (state.isPlaying) {
      // Non-fatal: keep it in the log and let the stream carry on.
      return;
    }

    _fatalErrorTimer?.cancel();
    _fatalErrorTimer = Timer(_fatalErrorGrace, () {
      // Still not playing after the grace period, so it really did fail.
      if (state.isPlaying) return;
      state = state.copyWith(
        failure: PlaybackFailure(_friendlyPlaybackMessage(message)),
        isBuffering: false,
      );
    });
  }

  /// Playback problems are the single most common support question for an
  /// IPTV client, and they are provider-specific. Logging them leaves a trail
  /// without putting anything in the user's face.
  static void _log(String message) {
    developer.log(message, name: 'free_iptv_player.player');
  }

  void _onPosition(Duration position) {
    state = state.copyWith(position: position);
    unawaited(_persistProgress());
  }

  Future<void> _persistProgress({bool force = false}) async {
    final media = state.media;
    if (media == null || media.isLive) return;
    if (state.duration <= Duration.zero) return;

    final now = DateTime.now();
    if (!force && now.difference(_lastPersist) < _persistInterval) return;
    _lastPersist = now;

    await ref
        .read(progressRepositoryProvider)
        .saveProgress(
          media: media,
          position: state.position,
          duration: state.duration,
        );
  }

  Future<void> _onCompleted() async {
    final media = state.media;
    if (media == null) return;
    // A finished title should leave "Continuar viendo" rather than sit at 100%.
    if (!media.isLive) {
      await ref
          .read(progressRepositoryProvider)
          .clearProgress(media.kind, media.itemId);
    }
    state = state.copyWith(isPlaying: false, controlsVisible: true);
    _controlsTimer?.cancel();
  }

  void _restartControlsTimer() {
    _controlsTimer?.cancel();
    if (!state.controlsVisible) {
      state = state.copyWith(controlsVisible: true);
    }
    _controlsTimer = Timer(_controlsTimeout, () {
      // Keep the chrome up while paused — the user is looking at it.
      if (state.isPlaying) {
        state = state.copyWith(controlsVisible: false);
      }
    });
  }

  /// libmpv errors are unreadable; map the common ones to something useful.
  static String _friendlyPlaybackMessage(String raw) {
    final lower = raw.toLowerCase();
    if (lower.contains('403') || lower.contains('forbidden')) {
      return 'El servidor rechazó la conexión (403). '
          'Puede que tu suscripción haya caducado o que se haya alcanzado '
          'el límite de conexiones simultáneas.';
    }
    if (lower.contains('404')) {
      return 'El canal ya no existe en el servidor (404). '
          'Actualiza la lista.';
    }
    if (lower.contains('timed out') || lower.contains('timeout')) {
      return 'El servidor no responde. Inténtalo de nuevo.';
    }
    if (lower.contains('unrecognized') || lower.contains('no such file')) {
      return 'El formato de este stream no se reconoce.';
    }
    return 'Error de reproducción: $raw';
  }
}

/// The window/system-bars adapter behind the fullscreen button.
///
/// A provider rather than a plain field so tests can swap in a fake and
/// assert that pressing F actually reaches the platform — the regression
/// that let the original bug through was precisely that nothing did.
final fullscreenServiceProvider = Provider<FullscreenService>(
  (ref) => const FullscreenService(),
);

final playerControllerProvider =
    NotifierProvider<PlayerController, PlayerState>(PlayerController.new);

/// Convenience selector so widgets only rebuild on visibility changes.
final controlsVisibleProvider = Provider<bool>(
  (ref) => ref.watch(playerControllerProvider.select((s) => s.controlsVisible)),
);

/// Resolves a resumable row back into something playable.
final resumeMediaProvider = Provider.family<PlayableMedia?, ProgressEntity>((
  ref,
  progress,
) {
  final url = progress.streamUrl;
  if (url == null || url.isEmpty) return null;
  return PlayableMedia(
    kind: progress.kind,
    itemId: progress.itemId,
    title: progress.title,
    subtitle: progress.subtitle,
    url: url,
    artworkUrl: progress.artworkUrl,
    startAt: progress.position,
    seriesId: progress.seriesId,
  );
});
