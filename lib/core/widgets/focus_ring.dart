import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_theme.dart';

/// A visible focus outline for widgets with no lifted state of their own —
/// rail items, icon buttons, table rows.
///
/// [strong] is set on televisions. At three metres a one-pixel translucent
/// border is simply invisible, so the ring gains a solid amber edge and a
/// halo; on a desktop that same treatment would be shouting.
class FocusRing extends StatelessWidget {
  const FocusRing({
    required this.visible,
    required this.child,
    this.radius = AppRadius.card,
    this.strong = false,
    super.key,
  });

  final bool visible;
  final Widget child;
  final Radius radius;

  /// Television emphasis: thicker, opaque, with a halo.
  final bool strong;

  @override
  Widget build(BuildContext context) => AnimatedContainer(
    duration: AppMotion.fast,
    curve: AppMotion.spatial,
    decoration: BoxDecoration(
      borderRadius: BorderRadius.all(radius),
      border: Border.all(
        color: visible
            ? (strong ? AppColors.amberLight : AppColors.borderStrong)
            : Colors.transparent,
        width: strong ? 2.5 : 1.5,
      ),
      boxShadow: visible && strong
          ? [
              BoxShadow(
                color: AppColors.amberLight.withValues(alpha: 0.4),
                blurRadius: 18,
                spreadRadius: 1,
              ),
            ]
          : null,
    ),
    child: child,
  );
}
