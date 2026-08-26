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

  /// The border width of a normal ring.
  ///
  /// Public because the border is not paint-only: a `BoxDecoration`'s `padding`
  /// getter returns `border.dimensions` (box_decoration.dart:220), so the
  /// `AnimatedContainer` below treats it as real outward padding — and it is
  /// unconditional, transparent rather than absent when [visible] is false, so
  /// the inset is always there. Anything sized to an exact external budget has
  /// to give [inset] back, and callers that must not shrink have to put the
  /// ring outside the box that owns the size.
  static const double borderWidth = 1.5;

  /// The border width of a [strong] ring.
  static const double strongBorderWidth = 2.5;

  /// What a normal ring takes off each axis of its child.
  static const double inset = borderWidth * 2;

  /// What a [strong] ring takes off each axis of its child.
  static const double strongInset = strongBorderWidth * 2;

  /// The halo's blur radius, and so roughly how far it paints outside the
  /// border. Any ancestor clip closer than this cuts it off.
  static const double haloBlur = 18;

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
        width: strong ? strongBorderWidth : borderWidth,
      ),
      boxShadow: visible && strong
          ? [
              BoxShadow(
                color: AppColors.amberLight.withValues(alpha: 0.4),
                blurRadius: haloBlur,
                spreadRadius: 1,
              ),
            ]
          : null,
    ),
    child: child,
  );
}
