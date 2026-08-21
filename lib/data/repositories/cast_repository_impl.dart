import 'dart:async';

import '../../core/error/failures.dart';
import '../../domain/entities/cast_device.dart';
import '../../domain/entities/playable_media.dart';
import '../../domain/repositories/cast_repository.dart';
import '../remote/dlna_controller.dart';
import '../remote/dlna_discovery.dart';

/// DLNA-backed casting.
///
/// Coverage note, stated plainly: this reaches DLNA/UPnP renderers, which is
/// most smart TVs (Samsung, LG, Sony, Philips, Panasonic) and many set-top
/// boxes. It does **not** reach Chromecast or Apple TV, which speak
/// proprietary protocols needing their native SDKs. On Apple platforms the UI
/// offers the system AirPlay route picker alongside this list, which is how
/// an Apple TV is reached.
class CastRepositoryImpl implements CastRepository {
  CastRepositoryImpl({DlnaDiscovery? discovery})
    : _discovery = discovery ?? DlnaDiscovery();

  final DlnaDiscovery _discovery;

  final _devicesController = StreamController<List<CastDevice>>.broadcast();
  final _sessionController = StreamController<CastSession?>.broadcast();

  final List<CastDevice> _devices = [];
  CastSession? _session;
  DlnaController? _controller;
  Timer? _poll;
  Future<void>? _activeScan;

  /// How often the receiver is asked where it is. Slow on purpose: each poll
  /// is two SOAP round-trips over Wi-Fi.
  static const _pollInterval = Duration(seconds: 3);

  @override
  Stream<List<CastDevice>> get devices async* {
    yield List.unmodifiable(_devices);
    yield* _devicesController.stream;
  }

  @override
  Stream<CastSession?> get session async* {
    yield _session;
    yield* _sessionController.stream;
  }

  @override
  bool get isSupported => true;

  @override
  Future<void> discover({Duration timeout = const Duration(seconds: 5)}) {
    // A scan already running is reused rather than stacked.
    return _activeScan ??= _runScan(timeout).whenComplete(() {
      _activeScan = null;
    });
  }

  Future<void> _runScan(Duration timeout) async {
    _devices.clear();
    _devicesController.add(const []);

    await for (final device in _discovery.discover(timeout: timeout)) {
      if (_devices.any((d) => d.id == device.id)) continue;
      _devices.add(device);
      _devicesController.add(List.unmodifiable(_devices));
    }
  }

  @override
  Future<void> castTo(CastDevice device, PlayableMedia media) async {
    await _stopPolling();

    final controller = DlnaController(device: device);
    _controller = controller;

    _emit(
      CastSession(
        device: device,
        state: CastPlaybackState.buffering,
        title: media.title,
      ),
    );

    try {
      await controller.setAndPlay(
        url: media.url,
        title: media.title,
        isLive: media.isLive,
      );
      _emit(
        CastSession(
          device: device,
          state: CastPlaybackState.playing,
          title: media.title,
        ),
      );
      _startPolling();
    } on Failure catch (failure) {
      _controller = null;
      _emit(
        CastSession(
          device: device,
          state: CastPlaybackState.error,
          title: media.title,
          errorMessage: failure.message,
        ),
      );
      rethrow;
    }
  }

  @override
  Future<void> play() async {
    await _controller?.play();
    _emit(_session?.copyWith(state: CastPlaybackState.playing));
  }

  @override
  Future<void> pause() async {
    await _controller?.pause();
    _emit(_session?.copyWith(state: CastPlaybackState.paused));
  }

  @override
  Future<void> seek(Duration position) async {
    await _controller?.seek(position);
    _emit(_session?.copyWith(position: position));
  }

  @override
  Future<void> setVolume(double volume) async {
    await _controller?.setVolume(volume);
    _emit(_session?.copyWith(volume: volume));
  }

  @override
  Future<void> disconnect() async {
    await _stopPolling();
    try {
      await _controller?.stop();
    } on Failure {
      // The receiver may already be gone; disconnecting must still succeed.
    }
    _controller = null;
    _emit(null);
  }

  @override
  void dispose() {
    _poll?.cancel();
    _devicesController.close();
    _sessionController.close();
  }

  // --- Internals ----------------------------------------------------------

  void _startPolling() {
    _poll?.cancel();
    _poll = Timer.periodic(_pollInterval, (_) async {
      final controller = _controller;
      final session = _session;
      if (controller == null || session == null) return;

      final info = await controller.positionInfo();
      final state = await controller.transportState();

      _emit(
        session.copyWith(
          position: info?.position,
          duration: info?.duration,
          state: state,
        ),
      );

      // The user stopped playback on the TV itself.
      if (state == CastPlaybackState.stopped) await disconnect();
    });
  }

  Future<void> _stopPolling() async {
    _poll?.cancel();
    _poll = null;
  }

  void _emit(CastSession? session) {
    _session = session;
    if (!_sessionController.isClosed) _sessionController.add(session);
  }
}
