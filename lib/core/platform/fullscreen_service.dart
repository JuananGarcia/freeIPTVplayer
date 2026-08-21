import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:window_manager/window_manager.dart';

/// Puts the app into real fullscreen, on whatever "fullscreen" means here.
///
/// The player used to keep an `isFullscreen` flag that nothing acted on: the
/// button swapped its icon and the window stayed exactly as it was. The flag
/// is meaningless unless somebody tells the platform, and the two platform
/// families disagree about who to tell:
///
/// * **Desktop** — it is a window property. `window_manager` covers macOS,
///   Windows and Linux; on macOS this is the same green-button fullscreen the
///   user already knows, Space and all.
/// * **Mobile** — there is no window. Fullscreen means hiding the status and
///   navigation bars, which is `SystemChrome`'s job. `immersiveSticky` is the
///   right mode for a video player: a swipe from the edge shows the bars
///   briefly and they slide away again on their own, so a stray gesture does
///   not permanently break the layout mid-film.
///
/// Every call is guarded. Failing to go fullscreen is a cosmetic
/// disappointment; throwing out of a keypress handler and killing the frame
/// is not, and window managers are exactly the kind of thing that behaves
/// differently on a tiling WM or a locked-down kiosk build.
class FullscreenService {
  const FullscreenService();

  /// True where a fullscreen request means anything at all.
  static bool get isSupported {
    if (kIsWeb) return false;
    return Platform.isMacOS ||
        Platform.isWindows ||
        Platform.isLinux ||
        Platform.isAndroid ||
        Platform.isIOS;
  }

  static bool get _isDesktop =>
      !kIsWeb && (Platform.isMacOS || Platform.isWindows || Platform.isLinux);

  /// Initialises the desktop window binding. Must run before `runApp`, and
  /// only on desktop — on mobile `window_manager` has nothing to bind to.
  static Future<void> ensureInitialized() async {
    if (!_isDesktop) return;
    await windowManager.ensureInitialized();
  }

  /// Enters or leaves fullscreen. Never throws.
  Future<void> setFullscreen(bool value) async {
    if (kIsWeb) return;
    try {
      if (_isDesktop) {
        await windowManager.setFullScreen(value);
        return;
      }
      await SystemChrome.setEnabledSystemUIMode(
        value ? SystemUiMode.immersiveSticky : SystemUiMode.edgeToEdge,
      );
    } catch (_) {
      // Cosmetic only — see the class comment.
    }
  }

  /// What the platform currently believes, which is not always what we last
  /// asked for: on macOS the user can leave fullscreen with the green button
  /// or Ctrl+Cmd+F without going through us at all.
  Future<bool> isFullscreen() async {
    if (!_isDesktop) return false;
    try {
      return await windowManager.isFullScreen();
    } catch (_) {
      return false;
    }
  }
}
