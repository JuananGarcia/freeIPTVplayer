import 'dart:async';

import '../../domain/entities/cast_device.dart';
import '../../domain/entities/playable_media.dart';
import '../../domain/repositories/cast_repository.dart';

/// Presents every casting protocol the build supports as one repository.
///
/// The sheet should not have to know that an Apple TV is reached differently
/// from a Samsung: it asks for devices, gets one list, and taps one of them.
/// This routes each call to whichever backend owns the chosen device, and
/// merges their device and session streams into one of each.
///
/// Only one session can be live at a time. Casting to a device on a different
/// backend disconnects the previous one first — two TVs playing the same
/// stream is never what the user meant, and a silently orphaned DLNA session
/// keeps polling a TV nobody is watching.
class CastRouterRepository implements CastRepository {
  /// [backends] maps each protocol to the repository that speaks it.
  /// Unsupported backends are dropped at construction, so a Windows build
  /// simply never sees the AirPlay entry.
  CastRouterRepository({required Map<CastProtocol, CastRepository> backends})
    : _byProtocol = {
        for (final entry in backends.entries)
          if (entry.value.isSupported) entry.key: entry.value,
      },
      _backends = [
        for (final backend in backends.values)
          if (backend.isSupported) backend,
      ];

  final Map<CastProtocol, CastRepository> _byProtocol;
  final List<CastRepository> _backends;

  CastRepository? _active;

  @override
  bool get isSupported => _backends.isNotEmpty;

  /// The union of every backend's devices, recomputed whenever any of them
  /// emits. Each backend's latest list is remembered so a DLNA sweep clearing
  /// its list does not also wipe the standing AirPlay entry.
  @override
  Stream<List<CastDevice>> get devices {
    if (_backends.isEmpty) return Stream.value(const []);

    final latest = <int, List<CastDevice>>{};
    final controller = StreamController<List<CastDevice>>.broadcast();
    final subscriptions = <StreamSubscription<List<CastDevice>>>[];

    void publish() {
      final merged = <CastDevice>[
        for (var index = 0; index < _backends.length; index++)
          ...?latest[index],
      ];
      if (!controller.isClosed) controller.add(List.unmodifiable(merged));
    }

    controller.onListen = () {
      for (var index = 0; index < _backends.length; index++) {
        final position = index;
        subscriptions.add(
          _backends[position].devices.listen((devices) {
            latest[position] = devices;
            publish();
          }),
        );
      }
    };

    controller.onCancel = () async {
      for (final subscription in subscriptions) {
        await subscription.cancel();
      }
      subscriptions.clear();
      await controller.close();
    };

    return controller.stream;
  }

  /// Whichever backend currently has a session. Backends with no session emit
  /// null, so the merged stream reports null only when nobody is casting.
  @override
  Stream<CastSession?> get session {
    if (_backends.isEmpty) return Stream.value(null);

    final latest = <int, CastSession?>{};
    final controller = StreamController<CastSession?>.broadcast();
    final subscriptions = <StreamSubscription<CastSession?>>[];

    void publish() {
      CastSession? winner;
      for (final candidate in latest.values) {
        if (candidate != null && candidate.isActive) {
          winner = candidate;
          break;
        }
        winner ??= candidate;
      }
      if (!controller.isClosed) controller.add(winner);
    }

    controller.onListen = () {
      for (var index = 0; index < _backends.length; index++) {
        final position = index;
        subscriptions.add(
          _backends[position].session.listen((session) {
            latest[position] = session;
            publish();
          }),
        );
      }
    };

    controller.onCancel = () async {
      for (final subscription in subscriptions) {
        await subscription.cancel();
      }
      subscriptions.clear();
      await controller.close();
    };

    return controller.stream;
  }

  @override
  Future<void> discover({Duration timeout = const Duration(seconds: 5)}) async {
    await Future.wait([
      for (final backend in _backends) backend.discover(timeout: timeout),
    ]);
  }

  @override
  Future<void> castTo(CastDevice device, PlayableMedia media) async {
    final backend = _backendFor(device);

    // Never leave a second receiver playing behind our back.
    if (_active != null && !identical(_active, backend)) {
      await _active!.disconnect();
    }

    _active = backend;
    await backend.castTo(device, media);
  }

  @override
  Future<void> play() async => _active?.play();

  @override
  Future<void> pause() async => _active?.pause();

  @override
  Future<void> seek(Duration position) async => _active?.seek(position);

  @override
  Future<void> setVolume(double volume) async => _active?.setVolume(volume);

  @override
  Future<void> disconnect() async {
    await _active?.disconnect();
    _active = null;
  }

  @override
  void dispose() {
    for (final backend in _backends) {
      backend.dispose();
    }
  }

  /// The backend that advertised [device], matched by protocol.
  ///
  /// Falls back to the first backend rather than throwing: every advertised
  /// device came from one of them, so a miss means a wiring mistake, and
  /// taking it out on the user mid-tap helps nobody.
  CastRepository _backendFor(CastDevice device) =>
      _byProtocol[device.protocol] ?? _backends.first;
}
