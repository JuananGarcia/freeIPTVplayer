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

/// The keys a television remote's directional pad sends.
///
/// These are the keys focus traversal needs: the four arrows become a
/// `DirectionalFocusIntent` and the centre an `ActivateIntent`, both through
/// `WidgetsApp`'s default `Shortcuts`. The player only gets to keep them while
/// no on-screen control is focused.
bool isDpadKey(LogicalKeyboardKey key) =>
    key == LogicalKeyboardKey.arrowUp ||
    key == LogicalKeyboardKey.arrowDown ||
    key == LogicalKeyboardKey.arrowLeft ||
    key == LogicalKeyboardKey.arrowRight ||
    key == LogicalKeyboardKey.select ||
    key == LogicalKeyboardKey.enter ||
    key == LogicalKeyboardKey.numpadEnter;

/// Maps a key to an action, or null to let the rest of the app handle it.
///
/// [chromeOwnsDpad] must be set when the player chrome is up on a television
/// *and* one of its controls holds focus. The D-pad then belongs entirely to
/// that control: the arrows have to reach `DirectionalFocusIntent` so the
/// transport bar can be traversed, and the centre has to reach the focused
/// button's `ActivateIntent` instead of toggling playback. `PlayerScreen`'s
/// key handler sits below `WidgetsApp`'s `Shortcuts` in the focus-node
/// ancestor chain and `FocusManager.handleKeyMessage` stops at the first
/// `handled` (focus_manager.dart:2236-2261), so a key this function claims
/// never becomes an intent at all.
///
/// The media transport keys are never released, so a remote with dedicated
/// rewind/fast-forward keys seeks whatever the chrome is doing.
PlayerAction? playerActionFor(
  LogicalKeyboardKey key, {
  required DeviceClass deviceClass,
  bool chromeOwnsDpad = false,
}) {
  // On a television the vertical D-pad has to stay free: the set has its own
  // volume keys, and up/down is how focus moves through the on-screen
  // controls. Swallowing them for volume traps the user on the video surface.
  if (deviceClass.isTv &&
      (key == LogicalKeyboardKey.arrowUp ||
          key == LogicalKeyboardKey.arrowDown)) {
    return null;
  }

  // Once a control actually holds focus, the rest of the D-pad goes with it.
  if (deviceClass.isTv && chromeOwnsDpad && isDpadKey(key)) return null;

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

/// What `PlayerScreen` must do with one key press.
enum PlayerKeyDisposition {
  /// Run [PlayerKeyResolution.action] and consume the press.
  command,

  /// Consume the press to bring the auto-hidden chrome back, and do nothing
  /// else. While the chrome is hidden its controls are excluded from focus, so
  /// directional traversal has nowhere to land: the first press wakes the
  /// chrome and the next one moves through it.
  wakeChrome,

  /// Let the press through, so `WidgetsApp`'s `Shortcuts` can turn it into a
  /// `DirectionalFocusIntent` or an `ActivateIntent`.
  release,
}

/// The outcome of [resolvePlayerKey].
class PlayerKeyResolution {
  const PlayerKeyResolution.command(PlayerAction this.action)
    : disposition = PlayerKeyDisposition.command;

  const PlayerKeyResolution.wakeChrome()
    : disposition = PlayerKeyDisposition.wakeChrome,
      action = null;

  const PlayerKeyResolution.release()
    : disposition = PlayerKeyDisposition.release,
      action = null;

  final PlayerKeyDisposition disposition;

  /// Non-null exactly when [disposition] is [PlayerKeyDisposition.command].
  final PlayerAction? action;
}

/// Decides what the player does with a key press.
///
/// The whole of the television input contract lives here so it can be tested
/// without pumping `PlayerScreen`, which `media_kit` makes impossible.
///
/// [chromeHasFocus] is whether one of the on-screen controls holds focus, as
/// opposed to focus being parked on the player's own scope. Together with
/// [controlsVisible] it decides who owns the D-pad:
///
///  * chrome up and focused — the chrome owns it, so every D-pad key is
///    released and the transport bar can be traversed and activated;
///  * chrome up but unfocused (it has just come back) — left and right still
///    seek, and up or down enters the chrome;
///  * chrome hidden — the player owns the D-pad, and any directional press
///    wakes the chrome first.
PlayerKeyResolution resolvePlayerKey(
  LogicalKeyboardKey key, {
  required DeviceClass deviceClass,
  required bool controlsVisible,
  required bool chromeHasFocus,
}) {
  final action = playerActionFor(
    key,
    deviceClass: deviceClass,
    chromeOwnsDpad: controlsVisible && chromeHasFocus,
  );
  if (action != null) return PlayerKeyResolution.command(action);
  if (!controlsVisible && isDpadKey(key)) {
    return const PlayerKeyResolution.wakeChrome();
  }
  return const PlayerKeyResolution.release();
}
