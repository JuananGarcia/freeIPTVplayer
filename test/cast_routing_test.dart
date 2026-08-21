import 'dart:async';

import 'package:airplay_cast/airplay_cast.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:free_iptv_player/data/repositories/cast_router_repository.dart';
import 'package:free_iptv_player/domain/entities/cast_device.dart';
import 'package:free_iptv_player/domain/entities/playable_media.dart';
import 'package:free_iptv_player/domain/entities/progress_entity.dart';
import 'package:free_iptv_player/domain/repositories/cast_repository.dart';

/// A backend that records what it was asked to do.
///
/// Deliberately not a mock library: the router's contract is small and the
/// assertions read better against a real object than against verify() calls.
class _FakeBackend implements CastRepository {
  _FakeBackend({
    required this.protocol,
    required this.deviceIds,
    this.isSupported = true,
  });

  final CastProtocol protocol;
  final List<String> deviceIds;

  @override
  final bool isSupported;

  final devicesController = StreamController<List<CastDevice>>.broadcast();
  final sessionController = StreamController<CastSession?>.broadcast();

  final castCalls = <CastDevice>[];
  int disconnectCalls = 0;
  int discoverCalls = 0;
  Duration? lastSeek;
  double? lastVolume;
  bool disposed = false;

  List<CastDevice> get advertised => [
    for (final id in deviceIds)
      CastDevice(id: id, name: id, protocol: protocol),
  ];

  @override
  Stream<List<CastDevice>> get devices async* {
    yield advertised;
    yield* devicesController.stream;
  }

  @override
  Stream<CastSession?> get session async* {
    yield null;
    yield* sessionController.stream;
  }

  @override
  Future<void> discover({Duration timeout = const Duration(seconds: 5)}) async {
    discoverCalls++;
  }

  @override
  Future<void> castTo(CastDevice device, PlayableMedia media) async {
    castCalls.add(device);
  }

  @override
  Future<void> play() async {}

  @override
  Future<void> pause() async {}

  @override
  Future<void> seek(Duration position) async => lastSeek = position;

  @override
  Future<void> setVolume(double volume) async => lastVolume = volume;

  @override
  Future<void> disconnect() async => disconnectCalls++;

  @override
  void dispose() => disposed = true;
}

const _media = PlayableMedia(
  kind: PlayableKind.channel,
  itemId: 1,
  title: 'Canal de prueba',
  url: 'http://stream.example.com/uno.m3u8',
  isLive: true,
);

void main() {
  group('AirPlayCast.canPlay', () {
    test('accepts the HLS that live IPTV is actually made of', () {
      expect(AirPlayCast.canPlay('http://stream.example.com/live/index.m3u8'),
          isTrue);
      expect(AirPlayCast.canPlay('https://vod.example.com/film.mp4'), isTrue);
      expect(AirPlayCast.canPlay('http://portal.example.com:8080/1234'), isTrue);
    });

    test('rejects Matroska, which AVFoundation cannot demux', () {
      expect(AirPlayCast.canPlay('http://vod.example.com/film.mkv'), isFalse);
      expect(AirPlayCast.canPlay('http://vod.example.com/film.avi'), isFalse);
    });

    test('rejects schemes AVFoundation does not speak', () {
      expect(AirPlayCast.canPlay('rtsp://cam.example.com/stream'), isFalse);
      expect(AirPlayCast.canPlay('rtmp://live.example.com/app'), isFalse);
    });

    test('ignores a query string when reading the extension', () {
      // A portal that appends a token must not be mistaken for an unsupported
      // container, nor an .mkv smuggled past the check by one.
      expect(
        AirPlayCast.canPlay('http://x.example/film.mp4?token=abc'),
        isTrue,
      );
      expect(
        AirPlayCast.canPlay('http://x.example/film.mkv?token=abc'),
        isFalse,
      );
    });
  });

  group('CastRouterRepository', () {
    late _FakeBackend dlna;
    late _FakeBackend airplay;
    late CastRouterRepository router;

    setUp(() {
      dlna = _FakeBackend(protocol: CastProtocol.dlna, deviceIds: ['tv-salon']);
      airplay = _FakeBackend(
        protocol: CastProtocol.airplay,
        deviceIds: ['airplay'],
      );
      router = CastRouterRepository(
        backends: {
          CastProtocol.dlna: dlna,
          CastProtocol.airplay: airplay,
        },
      );
    });

    tearDown(() {
      dlna.devicesController.close();
      dlna.sessionController.close();
      airplay.devicesController.close();
      airplay.sessionController.close();
    });

    /// The merged stream emits progressively — that is the point, DLNA
    /// discovery trickles in — so a settled read means draining the
    /// microtasks rather than taking `.first`, which would catch a partial
    /// merge from whichever backend reported soonest.
    Future<List<CastDevice>> settledDevices(
      CastRouterRepository target,
    ) async {
      final seen = <List<CastDevice>>[];
      final subscription = target.devices.listen(seen.add);
      await Future<void>.delayed(Duration.zero);
      await subscription.cancel();
      return seen.last;
    }

    test('merges the device lists of every backend', () async {
      expect(
        (await settledDevices(router)).map((d) => d.id),
        containsAll(<String>['tv-salon', 'airplay']),
      );
    });

    test('a DLNA sweep clearing its list keeps the AirPlay entry', () async {
      // The regression this guards: a rescan emits [] for DLNA, and a naive
      // merge would drop the standing AirPlay entry with it.
      final seen = <List<CastDevice>>[];
      final subscription = router.devices.listen(seen.add);
      await Future<void>.delayed(Duration.zero);

      dlna.devicesController.add(const []);
      await Future<void>.delayed(Duration.zero);

      expect(seen.last.map((d) => d.id), ['airplay']);
      await subscription.cancel();
    });

    test('routes a cast to the backend that owns the protocol', () async {
      await router.castTo(
        const CastDevice(
          id: 'airplay',
          name: 'Apple TV',
          protocol: CastProtocol.airplay,
        ),
        _media,
      );

      expect(airplay.castCalls, hasLength(1));
      expect(dlna.castCalls, isEmpty);
    });

    test('switching protocols disconnects the previous receiver', () async {
      await router.castTo(
        const CastDevice(id: 'tv-salon', name: 'TV', protocol: CastProtocol.dlna),
        _media,
      );
      await router.castTo(
        const CastDevice(
          id: 'airplay',
          name: 'Apple TV',
          protocol: CastProtocol.airplay,
        ),
        _media,
      );

      // Two TVs pulling the same stream is never what the user meant.
      expect(dlna.disconnectCalls, 1);
      expect(airplay.castCalls, hasLength(1));
    });

    test('casting twice to the same backend does not disconnect it', () async {
      const device =
          CastDevice(id: 'tv-salon', name: 'TV', protocol: CastProtocol.dlna);
      await router.castTo(device, _media);
      await router.castTo(device, _media);

      expect(dlna.disconnectCalls, 0);
      expect(dlna.castCalls, hasLength(2));
    });

    test('transport commands reach only the active backend', () async {
      await router.castTo(
        const CastDevice(
          id: 'airplay',
          name: 'Apple TV',
          protocol: CastProtocol.airplay,
        ),
        _media,
      );

      await router.seek(const Duration(seconds: 42));
      await router.setVolume(60);

      expect(airplay.lastSeek, const Duration(seconds: 42));
      expect(airplay.lastVolume, 60);
      expect(dlna.lastSeek, isNull);
      expect(dlna.lastVolume, isNull);
    });

    test('transport commands before any cast are harmless', () async {
      // The sheet can be opened and poked at before a device is chosen.
      await expectLater(router.play(), completes);
      await expectLater(router.disconnect(), completes);
    });

    test('an unsupported backend is dropped, entry and all', () async {
      final unsupported = _FakeBackend(
        protocol: CastProtocol.airplay,
        deviceIds: ['airplay'],
        isSupported: false,
      );
      final windowsLike = CastRouterRepository(
        backends: {
          CastProtocol.dlna: dlna,
          CastProtocol.airplay: unsupported,
        },
      );

      expect((await settledDevices(windowsLike)).map((d) => d.id), ['tv-salon']);
      expect(windowsLike.isSupported, isTrue);
    });

    test('discovery is asked of every backend', () async {
      await router.discover();
      expect(dlna.discoverCalls, 1);
      expect(airplay.discoverCalls, 1);
    });

    test('disposing the router disposes its backends', () {
      router.dispose();
      expect(dlna.disposed, isTrue);
      expect(airplay.disposed, isTrue);
    });
  });
}
