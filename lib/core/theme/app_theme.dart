import 'package:flutter/material.dart';

import 'app_colors.dart';
import 'app_typography.dart';

/// Geometry tokens: the design uses a consistent, generous radius ladder.
abstract final class AppRadius {
  static const chipSmall = Radius.circular(8);
  static const control = Radius.circular(11);
  static const button = Radius.circular(13);
  static const card = Radius.circular(16);
  static const navItem = Radius.circular(15);
  static const panelSmall = Radius.circular(20);
  static const panel = Radius.circular(22);
  static const surface = Radius.circular(24);
  static const bar = Radius.circular(26);
  static const pill = Radius.circular(999);

  static BorderRadius all(Radius r) => BorderRadius.all(r);
}

abstract final class AppSpacing {
  static const double gutterDesktop = 34;
  static const double gutterMobile = 22;
  static const double railWidth = 80;
  static const double topBarHeight = 74;
  static const double tabBarHeight = 68;
}

/// Motion curves lifted from the design's `cubic-bezier` declarations.
abstract final class AppMotion {
  /// `cubic-bezier(.2,.8,.2,1)` — the standard spatial ease.
  static const spatial = Cubic(0.2, 0.8, 0.2, 1);

  /// `cubic-bezier(.32,1.5,.42,1)` — overshooting pill on the mobile tab bar.
  static const overshoot = Cubic(0.32, 1.5, 0.42, 1);

  static const fast = Duration(milliseconds: 200);
  static const normal = Duration(milliseconds: 250);
  static const slow = Duration(milliseconds: 450);
  static const pill = Duration(milliseconds: 480);
}

abstract final class AppTheme {
  static ThemeData dark() {
    final base = ThemeData.dark(useMaterial3: true);
    return base.copyWith(
      scaffoldBackgroundColor: AppColors.canvas,
      canvasColor: AppColors.canvas,
      colorScheme: const ColorScheme.dark(
        surface: AppColors.canvas,
        primary: AppColors.amberDeep,
        onPrimary: AppColors.onAmber,
        secondary: AppColors.cyan,
        onSecondary: AppColors.canvasDeep,
        onSurface: AppColors.foreground,
      ),
      textTheme: AppType.textTheme(),
      dividerColor: AppColors.borderSubtle,
      splashFactory: InkSparkle.splashFactory,
      scrollbarTheme: ScrollbarThemeData(
        thumbColor: WidgetStatePropertyAll(
          Colors.white.withValues(alpha: 0.16),
        ),
        thickness: const WidgetStatePropertyAll(4),
        radius: const Radius.circular(2),
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: AppColors.canvasDeep.withValues(alpha: 0.92),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AppColors.borderSubtle),
        ),
        textStyle: AppType.body(size: 12, color: AppColors.foreground),
      ),
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
          TargetPlatform.macOS: FadeUpwardsPageTransitionsBuilder(),
          TargetPlatform.windows: FadeUpwardsPageTransitionsBuilder(),
          TargetPlatform.linux: FadeUpwardsPageTransitionsBuilder(),
        },
      ),
    );
  }
}
