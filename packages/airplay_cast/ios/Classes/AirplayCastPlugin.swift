import AVFoundation
import AVKit
import Flutter
import UIKit

/// AirPlay video for an app that does not otherwise use AVFoundation.
///
/// The app decodes with libmpv, whose picture AirPlay cannot see. So instead
/// of trying to forward frames, this hands the stream URL to an `AVPlayer`
/// with `allowsExternalPlayback` on: the Apple TV pulls and decodes the
/// stream itself, and the phone becomes the remote control. That is the
/// documented AirPlay video path, and it is also why the Apple TV can handle
/// 4K HEVC that would cook the phone's battery.
public class AirplayCastPlugin: NSObject, FlutterPlugin, FlutterStreamHandler {

  private var player: AVPlayer?
  private var playerItem: AVPlayerItem?
  private var eventSink: FlutterEventSink?
  private var timeObserver: Any?
  private var observations: [NSKeyValueObservation] = []
  private var routePickerView: AVRoutePickerView?

  private var isLive = false

  public static func register(with registrar: FlutterPluginRegistrar) {
    let instance = AirplayCastPlugin()

    let methods = FlutterMethodChannel(
      name: "io.github.juanangarcia.freeiptvplayer/airplay",
      binaryMessenger: registrar.messenger()
    )
    registrar.addMethodCallDelegate(instance, channel: methods)

    let events = FlutterEventChannel(
      name: "io.github.juanangarcia.freeiptvplayer/airplay/events",
      binaryMessenger: registrar.messenger()
    )
    events.setStreamHandler(instance)
  }

  // MARK: - Method channel

  public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "showRoutePicker":
      result(showRoutePicker())

    case "start":
      guard
        let arguments = call.arguments as? [String: Any],
        let url = arguments["url"] as? String
      else {
        result(FlutterError(code: "bad_args", message: "Falta la URL", details: nil))
        return
      }
      start(
        url: url,
        title: arguments["title"] as? String,
        positionMs: arguments["positionMs"] as? Int ?? 0,
        isLive: arguments["isLive"] as? Bool ?? false,
        autoPlay: arguments["autoPlay"] as? Bool ?? true,
        headers: arguments["headers"] as? [String: String] ?? [:]
      )
      result(nil)

    case "play":
      player?.play()
      emit()
      result(nil)

    case "pause":
      player?.pause()
      emit()
      result(nil)

    case "stop":
      stop()
      result(nil)

    case "seek":
      let ms = (call.arguments as? [String: Any])?["positionMs"] as? Int ?? 0
      player?.seek(
        to: CMTime(value: CMTimeValue(ms), timescale: 1000),
        toleranceBefore: .zero,
        toleranceAfter: .zero
      )
      result(nil)

    case "setVolume":
      let volume = (call.arguments as? [String: Any])?["volume"] as? Double ?? 1
      player?.volume = Float(volume)
      result(nil)

    default:
      result(FlutterMethodNotImplemented)
    }
  }

  // MARK: - Route picker

  /// Presents Apple's route picker.
  ///
  /// Third-party apps cannot enumerate AirPlay receivers, so the only way to
  /// let the user choose one is to show this. `AVRoutePickerView` has no
  /// "present" API either — it is a button — so it is parked in the hierarchy
  /// at zero alpha and its button is clicked programmatically.
  private func showRoutePicker() -> Bool {
    guard let host = Self.keyWindow() else { return false }

    let picker: AVRoutePickerView
    if let existing = routePickerView {
      picker = existing
    } else {
      picker = AVRoutePickerView(frame: CGRect(x: 0, y: 0, width: 44, height: 44))
      picker.prioritizesVideoDevices = true
      picker.alpha = 0.001
      picker.isUserInteractionEnabled = false
      routePickerView = picker
    }

    if picker.superview == nil {
      host.addSubview(picker)
    }

    guard let button = picker.subviews.compactMap({ $0 as? UIButton }).first else {
      return false
    }
    button.sendActions(for: .touchUpInside)
    return true
  }

  private static func keyWindow() -> UIWindow? {
    UIApplication.shared.connectedScenes
      .compactMap { $0 as? UIWindowScene }
      .flatMap { $0.windows }
      .first { $0.isKeyWindow }
  }

  // MARK: - Playback

  private func start(
    url: String,
    title: String?,
    positionMs: Int,
    isLive: Bool,
    autoPlay: Bool,
    headers: [String: String]
  ) {
    teardownPlayer()
    self.isLive = isLive

    guard let parsed = URL(string: url) else {
      emit(state: "error", error: "La dirección del stream no es válida.")
      return
    }

    // Playback must survive the lock screen and be allowed out over AirPlay.
    // Without this category external playback silently refuses to engage.
    do {
      try AVAudioSession.sharedInstance().setCategory(.playback, mode: .moviePlayback)
      try AVAudioSession.sharedInstance().setActive(true)
    } catch {
      // Non-fatal: playback usually still works, it just may not survive
      // being backgrounded.
    }

    // Protected portals answer 403 without the list's headers, exactly as
    // they do for the local engine.
    let options: [String: Any] = headers.isEmpty
      ? [:]
      : ["AVURLAssetHTTPHeaderFieldsKey": headers]

    let asset = AVURLAsset(url: parsed, options: options)
    let item = AVPlayerItem(asset: asset)
    let newPlayer = AVPlayer(playerItem: item)
    newPlayer.allowsExternalPlayback = true
    newPlayer.usesExternalPlaybackWhileExternalScreenIsActive = true

    playerItem = item
    player = newPlayer

    observe(player: newPlayer, item: item)

    if positionMs > 0 && !isLive {
      newPlayer.seek(to: CMTime(value: CMTimeValue(positionMs), timescale: 1000))
    }
    // Deliberately not playing when `autoPlay` is false. The route picker
    // has not been answered yet, and an AVPlayer with no layer attached
    // would pour the audio out of the local speaker while the user is still
    // deciding which Apple TV to send it to.
    if autoPlay { newPlayer.play() }
    emit(state: autoPlay ? "loading" : "paused")
  }

  private func observe(player: AVPlayer, item: AVPlayerItem) {
    observations = [
      player.observe(\.timeControlStatus, options: [.new]) { [weak self] _, _ in
        self?.emit()
      },
      player.observe(\.isExternalPlaybackActive, options: [.new]) { [weak self] _, _ in
        self?.emit()
      },
      item.observe(\.status, options: [.new]) { [weak self] observed, _ in
        guard let self else { return }
        if observed.status == .failed {
          self.emit(
            state: "error",
            error: Self.describe(error: observed.error)
          )
        } else {
          self.emit()
        }
      },
    ]

    // One tick a second is plenty for a progress bar and costs nothing.
    timeObserver = player.addPeriodicTimeObserver(
      forInterval: CMTime(seconds: 1, preferredTimescale: 1),
      queue: .main
    ) { [weak self] _ in
      self?.emit()
    }

    NotificationCenter.default.addObserver(
      self,
      selector: #selector(itemDidFinish),
      name: .AVPlayerItemDidPlayToEndTime,
      object: item
    )
  }

  @objc private func itemDidFinish() {
    emit(state: "ended")
  }

  private func stop() {
    teardownPlayer()
    emit(state: "idle")
  }

  private func teardownPlayer() {
    if let observer = timeObserver, let player {
      player.removeTimeObserver(observer)
    }
    timeObserver = nil
    observations.forEach { $0.invalidate() }
    observations = []
    if let playerItem {
      NotificationCenter.default.removeObserver(
        self,
        name: .AVPlayerItemDidPlayToEndTime,
        object: playerItem
      )
    }
    player?.pause()
    player = nil
    playerItem = nil
  }

  /// Turns AVFoundation's errors into something a viewer can act on, the same
  /// way the local engine's errors are translated.
  private static func describe(error: Error?) -> String {
    guard let error = error as NSError? else {
      return "El Apple TV no pudo reproducir este stream."
    }
    switch error.code {
    case -1009:
      return "Sin conexión a internet."
    case -1001:
      return "El servidor del stream no responde."
    case -11828, -11829:
      return "El Apple TV no entiende este formato. AirPlay reproduce HLS y "
        + "MP4; los .mkv y el RTSP solo funcionan en el reproductor local."
    case -12660, -16840, -1013:
      return "El servidor ha rechazado la petición: la suscripción puede "
        + "haber caducado o haber alcanzado el límite de conexiones."
    default:
      return "El Apple TV no pudo reproducir este stream."
    }
  }

  // MARK: - Event channel

  public func onListen(
    withArguments arguments: Any?,
    eventSink events: @escaping FlutterEventSink
  ) -> FlutterError? {
    eventSink = events
    emit()
    return nil
  }

  public func onCancel(withArguments arguments: Any?) -> FlutterError? {
    eventSink = nil
    return nil
  }

  private func emit(state forced: String? = nil, error: String? = nil) {
    guard let eventSink else { return }

    let resolved: String
    if let forced {
      resolved = forced
    } else if let player {
      switch player.timeControlStatus {
      case .playing: resolved = "playing"
      case .paused: resolved = "paused"
      case .waitingToPlayAtSpecifiedRate: resolved = "loading"
      @unknown default: resolved = "idle"
      }
    } else {
      resolved = "idle"
    }

    let durationSeconds = playerItem?.duration.seconds ?? 0
    let positionSeconds = player?.currentTime().seconds ?? 0

    eventSink([
      "state": resolved,
      "isExternalPlaybackActive": player?.isExternalPlaybackActive ?? false,
      "routeName": Self.boxed(Self.currentRouteName()),
      "positionMs": positionSeconds.isFinite ? Int(positionSeconds * 1000) : 0,
      "durationMs": (isLive || !durationSeconds.isFinite)
        ? 0
        : Int(durationSeconds * 1000),
      "errorMessage": Self.boxed(error),
    ])
  }

  /// Boxes an optional for the event channel. `??` cannot bridge `String?`
  /// and `NSNull`, and a bare optional in an `[String: Any]` literal is a
  /// coercion warning, so the choice is made explicitly.
  private static func boxed(_ value: String?) -> Any {
    guard let value else { return NSNull() }
    return value
  }

  /// The receiver's friendly name, so the UI can say "Apple TV del salón"
  /// rather than just "AirPlay".
  private static func currentRouteName() -> String? {
    let outputs = AVAudioSession.sharedInstance().currentRoute.outputs
    return outputs.first { $0.portType == .airPlay }?.portName
  }
}
