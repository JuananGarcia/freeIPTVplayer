import 'package:equatable/equatable.dart';

/// How a receiver is reached.
enum CastProtocol {
  /// UPnP / DLNA AVTransport. Spoken by most Samsung, LG, Sony, Philips and
  /// Panasonic TVs, and by set-top boxes like the Xbox and many Blu-ray
  /// players. Pure Dart — no plugin, works on every platform we ship.
  dlna('DLNA'),

  /// AirPlay, handed to the system route picker on Apple platforms.
  airplay('AirPlay');

  const CastProtocol(this.label);

  final String label;
}

/// A receiver the app can hand a stream to.
class CastDevice extends Equatable {
  const CastDevice({
    required this.id,
    required this.name,
    required this.protocol,
    this.model,
    this.manufacturer,
    this.controlUrl,
    this.iconUrl,
  });

  /// Stable identifier — the UPnP UDN, or a platform route id.
  final String id;

  /// Friendly name as advertised, e.g. "Salón (LG)".
  final String name;

  final CastProtocol protocol;

  final String? model;
  final String? manufacturer;

  /// Absolute URL of the AVTransport control endpoint (DLNA only).
  final String? controlUrl;

  final String? iconUrl;

  /// One-line description for the device list.
  String get subtitle {
    final parts = [
      if (manufacturer != null && manufacturer!.isNotEmpty) manufacturer!,
      if (model != null && model!.isNotEmpty) model!,
    ];
    return parts.isEmpty ? protocol.label : parts.join(' · ');
  }

  @override
  List<Object?> get props => [id, name, protocol, model, manufacturer, controlUrl];
}

/// What the receiver is doing.
enum CastPlaybackState { idle, buffering, playing, paused, stopped, error }

/// Live status of the active cast session.
class CastSession extends Equatable {
  const CastSession({
    required this.device,
    required this.state,
    this.title,
    this.position = Duration.zero,
    this.duration = Duration.zero,
    this.volume,
    this.errorMessage,
  });

  final CastDevice device;
  final CastPlaybackState state;
  final String? title;
  final Duration position;
  final Duration duration;

  /// 0–100 when the receiver reports it.
  final double? volume;

  final String? errorMessage;

  bool get isPlaying => state == CastPlaybackState.playing;

  bool get isActive =>
      state != CastPlaybackState.stopped && state != CastPlaybackState.idle;

  CastSession copyWith({
    CastPlaybackState? state,
    String? title,
    Duration? position,
    Duration? duration,
    double? volume,
    String? errorMessage,
    bool clearError = false,
  }) => CastSession(
    device: device,
    state: state ?? this.state,
    title: title ?? this.title,
    position: position ?? this.position,
    duration: duration ?? this.duration,
    volume: volume ?? this.volume,
    errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
  );

  @override
  List<Object?> get props => [
    device,
    state,
    title,
    position,
    duration,
    volume,
    errorMessage,
  ];
}
