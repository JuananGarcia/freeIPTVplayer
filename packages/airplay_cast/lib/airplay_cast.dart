import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// AirPlay playback on an Apple TV, driven by a native `AVPlayer`.
///
/// ## Why this exists at all
///
/// The app plays with media_kit (libmpv), which decodes into its own texture
/// and never touches AVFoundation. AirPlay only knows how to forward what
/// AVFoundation is playing, so there is no switch anywhere that would send
/// libmpv's picture to an Apple TV — the two pipelines simply do not meet.
///
/// The way out is the same one the DLNA path already takes: hand the receiver
/// the stream URL and let it pull the video itself. Here the "receiver" is a
/// native [AVPlayer] with `allowsExternalPlayback`, which is precisely the
/// AirPlay video path Apple documents. While a route is active the Apple TV
/// does the decoding and this app is just the remote control.
///
/// ## The cost, stated plainly
///
/// AVPlayer is not libmpv. It plays HLS, MP4, MOV and MPEG-TS, which covers
/// live IPTV and most VOD, but it will not open Matroska (`.mkv`) or RTSP.
/// [canPlay] answers that question before the UI offers the route, so the
/// user is never handed a button that is going to fail.
class AirPlayCast {
  AirPlayCast._();

  static final AirPlayCast instance = AirPlayCast._();

  static const MethodChannel _methods = MethodChannel(
    'io.github.juanangarcia.freeiptvplayer/airplay',
  );

  static const EventChannel _events = EventChannel(
    'io.github.juanangarcia.freeiptvplayer/airplay/events',
  );

  Stream<AirPlayStatus>? _status;

  /// True on the platforms that have AirPlay at all. Everywhere else every
  /// call below is a no-op, so callers do not need to branch.
  static bool get isSupported {
    if (kIsWeb) return false;
    return Platform.isIOS || Platform.isMacOS;
  }

  /// Whether AVPlayer stands a chance with this URL.
  ///
  /// Deliberately conservative: a container we are unsure about is reported
  /// as playable and allowed to fail loudly with a real error, rather than
  /// silently hiding a route that would have worked. The blocklist is the
  /// set of containers AVFoundation is known not to demux.
  static bool canPlay(String url) {
    final path = Uri.tryParse(url)?.path.toLowerCase() ?? url.toLowerCase();
    const unsupportedExtensions = ['.mkv', '.avi', '.flv', '.wmv', '.ogv'];
    if (unsupportedExtensions.any(path.endsWith)) return false;

    final scheme = Uri.tryParse(url)?.scheme.toLowerCase();
    // AVFoundation speaks HTTP(S) only; rtsp/rtmp are libmpv's territory.
    if (scheme != null && scheme != 'http' && scheme != 'https') return false;

    return true;
  }

  /// Live status of the native player: route name, transport state, position.
  ///
  /// Broadcast, so the sheet and the player controls can both listen.
  Stream<AirPlayStatus> get status {
    if (!isSupported) return const Stream<AirPlayStatus>.empty();
    return _status ??= _events
        .receiveBroadcastStream()
        .map((event) => AirPlayStatus.fromMap(
              (event as Map<Object?, Object?>).cast<String, Object?>(),
            ))
        .asBroadcastStream();
  }

  /// Shows the system AirPlay picker.
  ///
  /// The list of AirPlay receivers is not enumerable by third-party apps —
  /// only Apple's own picker may show it — so "choose an Apple TV" always
  /// means presenting this. Returns false when the picker could not be shown.
  Future<bool> showRoutePicker() async {
    if (!isSupported) return false;
    final shown = await _methods.invokeMethod<bool>('showRoutePicker');
    return shown ?? false;
  }

  /// Loads [url] into the native player.
  ///
  /// [headers] are applied to the asset request; protected portals answer 403
  /// without them, exactly as they do for the local engine.
  ///
  /// Pass `autoPlay: false` to load without starting. That is the right call
  /// while the route picker is still open: an `AVPlayer` with no layer
  /// attached would pour audio out of the local speaker while the user is
  /// still choosing which Apple TV to send it to.
  Future<void> start({
    required String url,
    String? title,
    Duration position = Duration.zero,
    bool isLive = false,
    bool autoPlay = true,
    Map<String, String> headers = const {},
  }) async {
    if (!isSupported) return;
    await _methods.invokeMethod<void>('start', {
      'url': url,
      'title': title,
      'positionMs': position.inMilliseconds,
      'isLive': isLive,
      'autoPlay': autoPlay,
      'headers': headers,
    });
  }

  Future<void> play() => _invoke('play');

  Future<void> pause() => _invoke('pause');

  Future<void> stop() => _invoke('stop');

  Future<void> seek(Duration position) =>
      _invoke('seek', {'positionMs': position.inMilliseconds});

  /// 0–1. AirPlay volume is the receiver's, so this may be ignored by the
  /// Apple TV depending on how the user has it configured.
  Future<void> setVolume(double volume) =>
      _invoke('setVolume', {'volume': volume.clamp(0.0, 1.0)});

  Future<void> _invoke(String method, [Map<String, Object?>? arguments]) async {
    if (!isSupported) return;
    await _methods.invokeMethod<void>(method, arguments);
  }
}

/// What the native player is doing.
enum AirPlayState { idle, loading, playing, paused, ended, error }

/// A snapshot of the native player, pushed on every meaningful change.
@immutable
class AirPlayStatus {
  const AirPlayStatus({
    this.state = AirPlayState.idle,
    this.isExternalPlaybackActive = false,
    this.routeName,
    this.position = Duration.zero,
    this.duration = Duration.zero,
    this.errorMessage,
  });

  factory AirPlayStatus.fromMap(Map<String, Object?> map) => AirPlayStatus(
        state: AirPlayState.values.firstWhere(
          (value) => value.name == map['state'],
          orElse: () => AirPlayState.idle,
        ),
        isExternalPlaybackActive: map['isExternalPlaybackActive'] == true,
        routeName: map['routeName'] as String?,
        position: Duration(milliseconds: (map['positionMs'] as num?)?.toInt() ?? 0),
        duration: Duration(milliseconds: (map['durationMs'] as num?)?.toInt() ?? 0),
        errorMessage: map['errorMessage'] as String?,
      );

  final AirPlayState state;

  /// True once the picture is actually leaving for the Apple TV. The gap
  /// between "the user picked a route" and this turning true is the
  /// handshake, and it is where the UI should show a spinner.
  final bool isExternalPlaybackActive;

  /// The receiver's name, as the system reports it ("Apple TV del salón").
  final String? routeName;

  final Duration position;
  final Duration duration;
  final String? errorMessage;

  bool get isPlaying => state == AirPlayState.playing;

  @override
  String toString() =>
      'AirPlayStatus(${state.name}, external: $isExternalPlaybackActive, '
      'route: $routeName)';
}
