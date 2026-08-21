import 'dart:async';

import 'package:airplay_cast/airplay_cast.dart';

import '../../core/error/failures.dart';
import '../../domain/entities/cast_device.dart';
import '../../domain/entities/playable_media.dart';
import '../../domain/repositories/cast_repository.dart';

/// AirPlay casting to an Apple TV.
///
/// Shaped as a [CastRepository] so the sheet does not care which protocol a
/// receiver speaks: an Apple TV lands in the same list as the DLNA TVs and is
/// tapped the same way.
///
/// Two things behave differently from DLNA and are worth knowing:
///
/// 1. **There is nothing to discover.** Apple does not let third-party apps
///    enumerate AirPlay receivers — only the system picker may list them. So
///    this advertises a single standing entry, and choosing it opens Apple's
///    picker. The Apple TV's real name only becomes known afterwards, from
///    the active route, and the session is relabelled then.
/// 2. **The stream is loaded before a route exists.** The player is created
///    paused on purpose; playback starts when the route goes live. Playing
///    first would push the audio out of the local speaker while the user is
///    still reading the picker.
class AirPlayCastRepository implements CastRepository {
  AirPlayCastRepository({AirPlayCast? plugin})
    : _plugin = plugin ?? AirPlayCast.instance;

  final AirPlayCast _plugin;

  final _sessionController = StreamController<CastSession?>.broadcast();

  StreamSubscription<AirPlayStatus>? _statusSubscription;
  CastSession? _session;
  PlayableMedia? _media;

  /// Set while waiting for the user to answer the route picker.
  Timer? _routeTimeout;

  /// How long to wait for a route before assuming the picker was dismissed.
  /// Generous: the user may be turning the TV on.
  static const _routeGrace = Duration(seconds: 45);

  /// The standing entry that stands in for "whatever the picker offers".
  static const _device = CastDevice(
    id: 'airplay',
    name: 'Apple TV (AirPlay)',
    protocol: CastProtocol.airplay,
    manufacturer: 'Apple',
  );

  @override
  bool get isSupported => AirPlayCast.isSupported;

  @override
  Stream<List<CastDevice>> get devices async* {
    yield isSupported ? const [_device] : const [];
  }

  @override
  Stream<CastSession?> get session async* {
    yield _session;
    yield* _sessionController.stream;
  }

  /// Nothing to sweep for — the entry is always there on Apple platforms.
  @override
  Future<void> discover({Duration timeout = const Duration(seconds: 5)}) async {}

  @override
  Future<void> castTo(CastDevice device, PlayableMedia media) async {
    if (!isSupported) {
      throw const PlaybackFailure('AirPlay solo está disponible en iPhone, iPad y Mac.');
    }

    if (!AirPlayCast.canPlay(media.url)) {
      throw const PlaybackFailure(
        'AirPlay no puede con este archivo. El Apple TV reproduce HLS y MP4; '
        'los .mkv y las direcciones RTSP solo funcionan en el reproductor '
        'local o en un televisor DLNA.',
      );
    }

    _media = media;
    _listenToStatus();

    _emit(
      CastSession(
        device: device,
        state: CastPlaybackState.buffering,
        title: media.title,
      ),
    );

    // Loaded but held: see the class comment on why this must not auto-play.
    await _plugin.start(
      url: media.url,
      title: media.title,
      position: media.startAt,
      isLive: media.isLive,
      autoPlay: false,
      headers: media.headers,
    );

    final shown = await _plugin.showRoutePicker();
    if (!shown) {
      await disconnect();
      throw const PlaybackFailure('No se pudo abrir el selector de AirPlay.');
    }

    _armRouteTimeout();
  }

  @override
  Future<void> play() async {
    await _plugin.play();
  }

  @override
  Future<void> pause() async {
    await _plugin.pause();
  }

  @override
  Future<void> seek(Duration position) => _plugin.seek(position);

  /// The app works in 0–100; AVPlayer in 0–1.
  @override
  Future<void> setVolume(double volume) =>
      _plugin.setVolume((volume / 100).clamp(0.0, 1.0));

  @override
  Future<void> disconnect() async {
    _routeTimeout?.cancel();
    _routeTimeout = null;
    await _statusSubscription?.cancel();
    _statusSubscription = null;
    await _plugin.stop();
    _media = null;
    _emit(null);
  }

  @override
  void dispose() {
    _routeTimeout?.cancel();
    _statusSubscription?.cancel();
    _sessionController.close();
  }

  // --- Internals ------------------------------------------------------------

  void _listenToStatus() {
    _statusSubscription?.cancel();
    _statusSubscription = _plugin.status.listen(_onStatus);
  }

  /// Gives up if the picker was dismissed without choosing anything.
  ///
  /// Without this the session would sit at "buffering" for ever, with a
  /// loaded native player nobody is going to use.
  void _armRouteTimeout() {
    _routeTimeout?.cancel();
    _routeTimeout = Timer(_routeGrace, () {
      final current = _session;
      if (current == null) return;
      if (current.state == CastPlaybackState.buffering) {
        unawaited(disconnect());
      }
    });
  }

  void _onStatus(AirPlayStatus status) {
    final media = _media;
    if (media == null) return;

    // The route went live: this is the moment playback may start without
    // leaking audio locally.
    if (status.isExternalPlaybackActive) {
      _routeTimeout?.cancel();
      _routeTimeout = null;
      if (status.state == AirPlayState.paused) {
        unawaited(_plugin.play());
      }
    }

    if (status.state == AirPlayState.error) {
      _emit(
        _session?.copyWith(
          state: CastPlaybackState.error,
          errorMessage: status.errorMessage ??
              'El Apple TV no pudo reproducir este stream.',
        ),
      );
      return;
    }

    if (status.state == AirPlayState.ended) {
      unawaited(disconnect());
      return;
    }

    _emit(
      CastSession(
        // Relabel with the receiver's real name once the system reports it.
        device: status.routeName == null
            ? _device
            : CastDevice(
                id: _device.id,
                name: status.routeName!,
                protocol: CastProtocol.airplay,
                manufacturer: 'Apple',
              ),
        state: _toPlaybackState(status),
        title: media.title,
        position: status.position,
        duration: status.duration,
      ),
    );
  }

  CastPlaybackState _toPlaybackState(AirPlayStatus status) {
    // Before the handshake completes the picture is not on the TV yet, and
    // "buffering" is the honest thing to show — the sheet spins on it.
    if (!status.isExternalPlaybackActive) return CastPlaybackState.buffering;

    return switch (status.state) {
      AirPlayState.playing => CastPlaybackState.playing,
      AirPlayState.paused => CastPlaybackState.paused,
      AirPlayState.loading => CastPlaybackState.buffering,
      AirPlayState.ended => CastPlaybackState.stopped,
      AirPlayState.error => CastPlaybackState.error,
      AirPlayState.idle => CastPlaybackState.idle,
    };
  }

  void _emit(CastSession? session) {
    _session = session;
    if (!_sessionController.isClosed) _sessionController.add(session);
  }
}
