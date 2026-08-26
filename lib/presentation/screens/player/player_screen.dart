import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:media_kit_video/media_kit_video.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/responsive.dart';
import '../../providers/platform_providers.dart';
import '../../providers/player_providers.dart';
import '../../shell/navigation_provider.dart';
import 'player_action.dart';
import 'widgets/player_controls.dart';
import 'widgets/player_gestures.dart';

/// The fullscreen player overlay.
///
/// Input handling differs by device class:
///  * **Desktop** — arrow keys seek and change volume, space toggles play,
///    F / Escape handle fullscreen, and the mouse wakes the chrome.
///  * **Mobile** — vertical drags on the right half change volume and on the
///    left half change brightness, horizontal drags scrub, double-tap skips.
///  * **Television** — while the chrome is hidden the D-pad drives playback:
///    left and right seek, the centre toggles play, and up or down wakes the
///    controls. Once the chrome is up and one of its buttons holds focus the
///    whole D-pad belongs to that button, so the transport bar, the track
///    menu, the cast button, fullscreen and close are all reachable. The
///    dedicated media keys seek either way. BACK is handled by the shell.
class PlayerScreen extends ConsumerStatefulWidget {
  const PlayerScreen({super.key});

  @override
  ConsumerState<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends ConsumerState<PlayerScreen> {
  /// The player's own focus scope.
  ///
  /// The player is a sibling in the shell's `Stack`, not a route, so nothing
  /// installs a scope for it the way a `ModalRoute` does for the search sheet,
  /// the cast sheet and the track menu. Without one, directional traversal
  /// would draw its candidates from the shell's scope — `inDirection` reads
  /// `nearestScope.traversalDescendants` (focus_traversal.dart:1323) — and the
  /// D-pad would walk into the section behind the video.
  ///
  /// It also carries [_onKey]. A scope node stays in the primary focus'
  /// ancestor chain even when it is itself the primary focus, which is where
  /// focus parks whenever the chrome is hidden and [ExcludeFocus] has made its
  /// controls unfocusable — so the remote never goes dead.
  final FocusScopeNode _scopeNode = FocusScopeNode(debugLabel: 'player');

  late final VideoController _videoController;

  @override
  void initState() {
    super.initState();
    _videoController = VideoController(
      ref.read(playerControllerProvider.notifier).player,
    );
    // Shortcuts only work while the player owns focus. On a television
    // `AmberPlayButton` claims it (it carries `autofocus`), which gives
    // directional traversal a real anchor with a real rect; everywhere else
    // nothing in the chrome does. Park focus on the scope itself when nothing
    // has, so `_onKey` is always in the primary focus' ancestor chain.
    //
    // This does not fight the autofocus: `FocusManager.applyFocusChangesIfNeeded`
    // drains `_pendingAutofocuses` after this callback has run, and the
    // autofocus request then overrides `_markedForFocus` (verified in
    // test/player_focus_test.dart).
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !_scopeNode.hasFocus) _scopeNode.requestScopeFocus();
    });
  }

  @override
  void dispose() {
    _scopeNode.dispose();
    super.dispose();
  }

  Future<void> _close() async {
    await ref.read(playerControllerProvider.notifier).close();
    if (mounted) ref.read(playerVisibleProvider.notifier).hide();
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }

    final controller = ref.read(playerControllerProvider.notifier);

    final resolution = resolvePlayerKey(
      event.logicalKey,
      deviceClass: ref.read(deviceClassProvider),
      controlsVisible: ref.read(playerControllerProvider).controlsVisible,
      // `_onKey` only ever runs for focus inside this scope, so the scope
      // holding primary focus itself is exactly the case where no control does.
      chromeHasFocus: !_scopeNode.hasPrimaryFocus,
    );

    switch (resolution.disposition) {
      case PlayerKeyDisposition.release:
        return KeyEventResult.ignored;
      case PlayerKeyDisposition.wakeChrome:
        controller.wake();
        return KeyEventResult.handled;
      case PlayerKeyDisposition.command:
        break;
    }

    controller.wake();

    switch (resolution.action!) {
      case PlayerAction.togglePlay:
        controller.togglePlay();
      case PlayerAction.forward:
        controller.skip(const Duration(seconds: 10));
      case PlayerAction.back:
        controller.skip(const Duration(seconds: -10));
      case PlayerAction.volumeUp:
        controller.adjustVolume(5);
      case PlayerAction.volumeDown:
        controller.adjustVolume(-5);
      case PlayerAction.toggleMute:
        final volume = ref.read(playerControllerProvider).volume;
        controller.setVolume(volume > 0 ? 0 : 100);
      case PlayerAction.toggleFullscreen:
        controller.toggleFullscreen();
      case PlayerAction.close:
        if (ref.read(playerControllerProvider).isFullscreen) {
          controller.setFullscreen(false);
        } else {
          _close();
        }
    }
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(playerControllerProvider);
    final controller = ref.read(playerControllerProvider.notifier);
    final compact = Breakpoints.of(context).isCompact;

    return FocusScope(
      node: _scopeNode,
      onKeyEvent: _onKey,
      child: MouseRegion(
        // Any pointer movement brings the chrome back.
        onHover: (_) => controller.wake(),
        cursor: state.controlsVisible
            ? SystemMouseCursors.basic
            : SystemMouseCursors.none,
        child: ColoredBox(
          color: AppColors.canvasDeep,
          child: Stack(
            fit: StackFit.expand,
            children: [
              // The video surface itself.
              Video(
                controller: _videoController,
                controls: NoVideoControls,
                fill: AppColors.canvasDeep,
              ),

              // Gesture layer sits above the video, below the chrome.
              PlayerGestures(
                enableTouchGestures: compact || isMobilePlatform,
                onTap: () => state.controlsVisible
                    ? controller.hideControls()
                    : controller.wake(),
                onDoubleTapLeft: () =>
                    controller.skip(const Duration(seconds: -10)),
                onDoubleTapRight: () =>
                    controller.skip(const Duration(seconds: 10)),
                onVolumeDelta: controller.adjustVolume,
                onSeekDelta: (seconds) =>
                    controller.skip(Duration(seconds: seconds.round())),
                onWake: controller.wake,
              ),

              if (state.isBuffering)
                const Center(
                  child: SizedBox(
                    width: 44,
                    height: 44,
                    child: CircularProgressIndicator(
                      color: AppColors.cyan,
                      strokeWidth: 2.5,
                    ),
                  ),
                ),

              // Auto-hiding chrome: fades and lifts, matching the design.
              IgnorePointer(
                ignoring: !state.controlsVisible,
                child: AnimatedOpacity(
                  opacity: state.controlsVisible ? 1 : 0,
                  duration: const Duration(milliseconds: 400),
                  child: AnimatedSlide(
                    offset: Offset(0, state.controlsVisible ? 0 : 0.02),
                    duration: const Duration(milliseconds: 400),
                    curve: AppMotion.spatial,
                    // `IgnorePointer` above only stops pointers. Without this
                    // the D-pad would move focus onto invisible buttons, with
                    // no highlight anywhere on screen.
                    child: ExcludeFocus(
                      excluding: !state.controlsVisible,
                      child: PlayerControls(
                        state: state,
                        compact: compact,
                        onClose: _close,
                      ),
                    ),
                  ),
                ),
              ),

              if (state.failure != null)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: compact ? 180 : 200,
                  child: Center(
                    child: _PlaybackError(
                      message: state.failure!.message,
                      onDismiss: controller.clearFailure,
                      onRetry: () {
                        final media = state.media;
                        controller.clearFailure();
                        if (media != null) controller.open(media);
                      },
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PlaybackError extends StatelessWidget {
  const _PlaybackError({
    required this.message,
    required this.onDismiss,
    required this.onRetry,
  });

  final String message;
  final VoidCallback onDismiss;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: const BoxConstraints(maxWidth: 460),
    child: Container(
      margin: const EdgeInsets.symmetric(horizontal: 24),
      padding: const EdgeInsets.fromLTRB(18, 16, 12, 16),
      decoration: BoxDecoration(
        color: const Color(0xFF1A1012).withValues(alpha: 0.95),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: AppColors.amberDeep.withValues(alpha: 0.4),
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0xA6000000),
            blurRadius: 40,
            offset: Offset(0, 14),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.warning_amber_rounded,
            color: AppColors.amberLight,
            size: 20,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  message,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Colors.white.withValues(alpha: 0.86),
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    TextButton(
                      onPressed: onRetry,
                      child: const Text('Reintentar'),
                    ),
                    TextButton(
                      onPressed: onDismiss,
                      child: const Text('Cerrar aviso'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}
