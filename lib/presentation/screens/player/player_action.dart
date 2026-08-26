import 'package:flutter/services.dart';

import '../../../core/platform/device_class.dart';

/// What a key press asks the player to do.
///
/// Split out of `PlayerScreen` so the mapping is unit-testable: `media_kit`
/// needs native libraries the widget-test harness does not have, so the
/// screen itself cannot be pumped.
enum PlayerAction {
  togglePlay,
  forward,
  back,
  volumeUp,
  volumeDown,
  toggleMute,
  toggleFullscreen,
  close,
}

/// Maps a key to an action, or null to let the rest of the app handle it.
PlayerAction? playerActionFor(
  LogicalKeyboardKey key, {
  required DeviceClass deviceClass,
}) {
  // On a television the vertical D-pad has to stay free: the set has its own
  // volume keys, and up/down is how focus moves through the on-screen
  // controls. Swallowing them for volume traps the user on the video surface.
  if (deviceClass.isTv &&
      (key == LogicalKeyboardKey.arrowUp ||
          key == LogicalKeyboardKey.arrowDown)) {
    return null;
  }

  return switch (key) {
    LogicalKeyboardKey.space ||
    LogicalKeyboardKey.select ||
    LogicalKeyboardKey.enter ||
    LogicalKeyboardKey.numpadEnter ||
    LogicalKeyboardKey.mediaPlayPause ||
    LogicalKeyboardKey.mediaPlay ||
    LogicalKeyboardKey.mediaPause => PlayerAction.togglePlay,

    LogicalKeyboardKey.arrowRight ||
    LogicalKeyboardKey.mediaFastForward ||
    LogicalKeyboardKey.mediaTrackNext => PlayerAction.forward,

    LogicalKeyboardKey.arrowLeft ||
    LogicalKeyboardKey.mediaRewind ||
    LogicalKeyboardKey.mediaTrackPrevious => PlayerAction.back,

    LogicalKeyboardKey.arrowUp => PlayerAction.volumeUp,
    LogicalKeyboardKey.arrowDown => PlayerAction.volumeDown,
    LogicalKeyboardKey.keyM => PlayerAction.toggleMute,
    LogicalKeyboardKey.keyF => PlayerAction.toggleFullscreen,

    // NOT `goBack`: the hardware/remote BACK button reaches the app through
    // the navigation channel as `popRoute`, which the shell's PopScope owns
    // (Task 13). Mapping it here too would close the player AND then navigate
    // home, because PopScope would see the player already hidden and fall
    // through to its next branch.
    LogicalKeyboardKey.escape ||
    LogicalKeyboardKey.mediaStop => PlayerAction.close,

    _ => null,
  };
}
