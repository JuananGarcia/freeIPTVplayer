import 'dart:ui';

import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_theme.dart';

/// The design's `backdrop-filter: blur(40px)` glass panel.
///
/// Everything raised above the canvas — the rail, the channel table, the
/// player control bar, the mobile tab bar — is one of these.
class GlassSurface extends StatelessWidget {
  const GlassSurface({
    required this.child,
    this.radius = AppRadius.panel,
    this.fill,
    this.borderColor,
    this.padding,
    this.blur = 40,
    this.shadows,
    this.highlightTop = true,
    this.border,
    super.key,
  });

  /// Raised variant with the design's deep drop shadow — used for the player
  /// bar and the mobile tab bar.
  const GlassSurface.raised({
    required Widget child,
    Radius radius = AppRadius.bar,
    EdgeInsetsGeometry? padding,
    Key? key,
  }) : this(
         child: child,
         radius: radius,
         padding: padding,
         fill: null,
         shadows: _raisedShadows,
         key: key,
       );

  final Widget child;
  final Radius radius;

  /// Defaults to [AppColors.glassPanel].
  final Color? fill;

  final Color? borderColor;
  final EdgeInsetsGeometry? padding;
  final double blur;
  final List<BoxShadow>? shadows;

  /// The `inset 0 1px 0 rgba(255,255,255,.14)` top highlight.
  final bool highlightTop;

  final BoxBorder? border;

  static const _raisedShadows = [
    BoxShadow(color: Color(0x99000000), blurRadius: 80, offset: Offset(0, 30)),
  ];

  @override
  Widget build(BuildContext context) {
    final borderRadius = BorderRadius.all(radius);

    Widget surface = DecoratedBox(
      decoration: BoxDecoration(
        color: fill ?? AppColors.glassPanel,
        borderRadius: borderRadius,
        border:
            border ??
            Border.all(color: borderColor ?? AppColors.borderSubtle),
      ),
      child: padding == null
          ? child
          : Padding(padding: padding!, child: child),
    );

    if (highlightTop) {
      surface = Stack(
        children: [
          surface,
          // A 1px inner highlight along the top edge, as in the CSS inset.
          Positioned(
            left: radius.x,
            right: radius.x,
            top: 0,
            height: 1,
            child: IgnorePointer(
              child: ColoredBox(color: Colors.white.withValues(alpha: 0.14)),
            ),
          ),
        ],
      );
    }

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: borderRadius,
        boxShadow: shadows,
      ),
      child: ClipRRect(
        borderRadius: borderRadius,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: blur / 2, sigmaY: blur / 2),
          child: surface,
        ),
      ),
    );
  }
}

/// A non-blurred translucent surface. Cheaper than [GlassSurface] and used
/// where there is nothing meaningful behind it to blur (list rows, chips).
class FlatSurface extends StatelessWidget {
  const FlatSurface({
    required this.child,
    this.radius = AppRadius.card,
    this.fill,
    this.borderColor,
    this.padding,
    super.key,
  });

  final Widget child;
  final Radius radius;
  final Color? fill;
  final Color? borderColor;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) => Container(
    padding: padding,
    decoration: BoxDecoration(
      color: fill ?? AppColors.glassChip,
      borderRadius: BorderRadius.all(radius),
      border: Border.all(color: borderColor ?? AppColors.borderSubtle),
    ),
    child: child,
  );
}
