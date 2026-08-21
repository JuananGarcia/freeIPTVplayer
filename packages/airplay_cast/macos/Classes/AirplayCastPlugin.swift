import AVFoundation
import AVKit
import Cocoa
import FlutterMacOS

/// AirPlay video from the Mac app. See the iOS plugin for why this hands the
/// URL to an `AVPlayer` instead of trying to forward libmpv's picture.
///
/// The differences from iOS are all AppKit's: there is no `AVAudioSession`,
/// so the receiver's name is not available to us and the route is reported
/// generically; and the route picker is an `NSView` whose button is clicked
/// with `performClick` rather than a UIKit action.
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
      binaryMessenger: registrar.messenger
    )
    registrar.addMethodCallDelegate(instance, channel: methods)

    let events = FlutterEventChannel(
      name: "io.github.juanangarcia.freeiptvplayer/airplay/events",
      binaryMessenger: registrar.messenger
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

  private func showRoutePicker() -> Bool {
    guard #available(macOS 10.15, *) else { return false }
    guard let host = NSApplication.shared.keyWindow?.contentView else { return false }

    let picker: AVRoutePickerView
    if let existing = routePickerView {
      picker = existing
    } else {
      picker = AVRoutePickerView(frame: NSRect(x: 0, y: 0, width: 44, height: 44))
      picker.isRoutePickerButtonBordered = false
      picker.alphaValue = 0.001
      routePickerView = picker
    }

    if picker.superview == nil {
      host.addSubview(picker)
    }

    guard let button = picker.subviews.compactMap({ $0 as? NSButton }).first else {
      return false
    }
    button.performClick(nil)
    return true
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

    let options: [String: Any] = headers.isEmpty
      ? [:]
      : ["AVURLAssetHTTPHeaderFieldsKey": headers]

    let asset = AVURLAsset(url: parsed, options: options)
    let item = AVPlayerItem(asset: asset)
    let newPlayer = AVPlayer(playerItem: item)
    newPlayer.allowsExternalPlayback = true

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
          self.emit(state: "error", error: Self.describe(error: observed.error))
        } else {
          self.emit()
        }
      },
    ]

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

  /// Boxes an optional for the event channel. `??` cannot bridge `String?`
  /// and `NSNull`, and a bare optional in an `[String: Any]` literal is a
  /// coercion warning, so the choice is made explicitly.
  private static func boxed(_ value: String?) -> Any {
    guard let value else { return NSNull() }
    return value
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
    let external = player?.isExternalPlaybackActive ?? false

    eventSink([
      "state": resolved,
      "isExternalPlaybackActive": external,
      // AppKit exposes no route name; the sheet falls back to "AirPlay".
      "routeName": Self.boxed(external ? "AirPlay" : nil),
      "positionMs": positionSeconds.isFinite ? Int(positionSeconds * 1000) : 0,
      "durationMs": (isLive || !durationSeconds.isFinite)
        ? 0
        : Int(durationSeconds * 1000),
      "errorMessage": Self.boxed(error),
    ])
  }
}
