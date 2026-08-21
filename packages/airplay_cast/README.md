# airplay_cast

AirPlay video to an Apple TV, for a Flutter app that does **not** play through
AVFoundation.

Part of [Free IPTV Player](https://github.com/JuananGarcia/freeIPTVplayer).
Not published to pub.dev — it is consumed as a path dependency.

## The problem it solves

The host app decodes with media_kit (libmpv), which renders into its own
texture and never touches AVFoundation. AirPlay can only forward what
AVFoundation is playing, so there is no switch anywhere that would send
libmpv's picture to an Apple TV: the two pipelines never meet.

## How it works

Rather than forwarding frames, this hands the receiver the stream URL and lets
it pull the video itself — the same trick the app's DLNA path uses. Here the
"receiver" is a native `AVPlayer` with `allowsExternalPlayback`, which is the
AirPlay video path Apple documents. While a route is live the Apple TV does
the decoding and the app is just the remote control.

A consequence worth knowing: AVPlayer is not libmpv. It plays HLS, MP4, MOV
and MPEG-TS — which covers live IPTV and most VOD — but it will not open
Matroska (`.mkv`) or RTSP. `AirPlayCast.canPlay` answers that before the UI
offers the route, so the user is never handed a button that is going to fail.

## Usage

```dart
final airplay = AirPlayCast.instance;

if (AirPlayCast.isSupported && AirPlayCast.canPlay(url)) {
  // Load held, so no audio leaks out of the local speaker while the user is
  // still reading the picker.
  await airplay.start(url: url, title: title, autoPlay: false, headers: headers);
  await airplay.showRoutePicker();

  airplay.status.listen((status) {
    if (status.isExternalPlaybackActive) airplay.play();
  });
}
```

`showRoutePicker` presents Apple's own picker. Third-party apps cannot
enumerate AirPlay receivers, so this is the only way to let the user choose
one.

## Platforms

| Platform | Minimum | Notes |
|---|---|---|
| iOS | 13.0 | Route name read from the audio session |
| macOS | 10.15 | AppKit exposes no route name; reports `AirPlay` |

## Licence

MIT — see [LICENSE](LICENSE).
