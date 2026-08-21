import '../entities/cast_device.dart';
import '../entities/playable_media.dart';

/// Sends playback to a TV instead of showing it in the app window.
///
/// The app streams plain HTTP URLs, so "casting" here means handing the
/// receiver the URL and letting it pull the stream directly. That is far
/// better than mirroring pixels: no re-encode, no battery drain, and the TV
/// decodes 4K HEVC that a laptop would struggle with.
abstract interface class CastRepository {
  /// Receivers found so far. Emits progressively as discovery responses
  /// arrive, so the UI can populate the list while the scan is still running.
  Stream<List<CastDevice>> get devices;

  /// The active session, or null when playing locally.
  Stream<CastSession?> get session;

  /// Whether this build can discover anything at all.
  bool get isSupported;

  /// Starts a discovery sweep. Safe to call repeatedly; a scan already in
  /// flight is reused.
  Future<void> discover({Duration timeout = const Duration(seconds: 5)});

  /// Hands [media] to [device] and starts playback there.
  ///
  /// Throws a [Failure] when the receiver rejects the stream.
  Future<void> castTo(CastDevice device, PlayableMedia media);

  Future<void> play();

  Future<void> pause();

  Future<void> seek(Duration position);

  Future<void> setVolume(double volume);

  /// Stops the receiver and returns playback to the app.
  Future<void> disconnect();

  void dispose();
}
