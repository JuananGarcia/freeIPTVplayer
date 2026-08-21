import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// Layout modes the app renders.
///
/// The split is by available width, not by platform: an iPad in landscape and
/// a small desktop window should both get the rail layout, and a phone-sized
/// desktop window should get the tab bar.
enum LayoutMode {
  /// < 700 dp — bottom tab bar, single column.
  compact,

  /// 700–1100 dp — rail, but denser grids (iPad portrait, small windows).
  medium,

  /// > 1100 dp — the full desktop composition.
  expanded;

  bool get usesRail => this != LayoutMode.compact;

  bool get isCompact => this == LayoutMode.compact;
}

abstract final class Breakpoints {
  static const double medium = 700;
  static const double expanded = 1100;

  static LayoutMode of(BuildContext context) =>
      fromWidth(MediaQuery.sizeOf(context).width);

  static LayoutMode fromWidth(double width) {
    if (width < medium) return LayoutMode.compact;
    if (width < expanded) return LayoutMode.medium;
    return LayoutMode.expanded;
  }
}

/// Whether this build runs on a platform with a physical keyboard and mouse.
///
/// Used to decide between hover affordances plus arrow-key seeking, and
/// touch gestures for volume and brightness.
bool get isDesktopPlatform {
  if (kIsWeb) return true;
  return Platform.isMacOS || Platform.isWindows || Platform.isLinux;
}

bool get isMobilePlatform {
  if (kIsWeb) return false;
  return Platform.isAndroid || Platform.isIOS;
}

/// Horizontal page padding, matching the design's 34 px desktop / 22 px
/// mobile gutters.
double gutterFor(LayoutMode mode) => mode.isCompact ? 22 : 34;
