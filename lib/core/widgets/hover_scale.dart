import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Scales its child up on pointer hover — the design's card lift.
class HoverScale extends StatefulWidget {
  const HoverScale({
    required this.child,
    this.scale = 1.045,
    this.duration = AppMotion.slow,
    this.enabled = true,
    super.key,
  });

  final Widget child;
  final double scale;
  final Duration duration;
  final bool enabled;

  @override
  State<HoverScale> createState() => _HoverScaleState();
}

class _HoverScaleState extends State<HoverScale> {
  bool _hovered = false;
  bool _focused = false;

  /// Hover and focus produce the same lift: a remote control has no pointer,
  /// so focus is the only way the card can signal it is the one that will
  /// respond.
  bool get _active => _hovered || _focused;

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled) return widget.child;
    return FocusableActionDetector(
      descendantsAreFocusable: true,
      mouseCursor: SystemMouseCursors.click,
      onShowHoverHighlight: (value) {
        if (value != _hovered) setState(() => _hovered = value);
      },
      // NOT `onShowFocusHighlight`: it is gated on Flutter's
      // `FocusHighlightMode`, which starts as `touch` on the Android family
      // (Android TV and Fire TV included) and only flips to `traditional`
      // once a keyboard-shaped event is seen — see
      // FocusableActionDetector's `_canShowHighlight` in
      // packages/flutter/lib/src/widgets/actions.dart. It would stay silent
      // for an autofocused item until some later key press. `onFocusChange`
      // reports raw focus state, which is what a remote-first UI needs.
      onFocusChange: (value) {
        if (value != _focused) setState(() => _focused = value);
      },
      child: AnimatedScale(
        scale: _active ? widget.scale : 1.0,
        duration: widget.duration,
        curve: AppMotion.spatial,
        child: widget.child,
      ),
    );
  }
}

/// Lifts its child a couple of pixels on hover — used for buttons, where a
/// scale would blur the text.
class HoverLift extends StatefulWidget {
  const HoverLift({
    required this.child,
    this.offset = -2,
    this.enabled = true,
    super.key,
  });

  final Widget child;
  final double offset;
  final bool enabled;

  @override
  State<HoverLift> createState() => _HoverLiftState();
}

class _HoverLiftState extends State<HoverLift> {
  bool _hovered = false;
  bool _focused = false;

  /// Hover and focus produce the same lift: a remote control has no pointer,
  /// so focus is the only way the card can signal it is the one that will
  /// respond.
  bool get _active => _hovered || _focused;

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled) return widget.child;
    return FocusableActionDetector(
      descendantsAreFocusable: true,
      mouseCursor: SystemMouseCursors.click,
      onShowHoverHighlight: (value) {
        if (value != _hovered) setState(() => _hovered = value);
      },
      // NOT `onShowFocusHighlight`: it is gated on Flutter's
      // `FocusHighlightMode`, which starts as `touch` on the Android family
      // (Android TV and Fire TV included) and only flips to `traditional`
      // once a keyboard-shaped event is seen — see
      // FocusableActionDetector's `_canShowHighlight` in
      // packages/flutter/lib/src/widgets/actions.dart. It would stay silent
      // for an autofocused item until some later key press. `onFocusChange`
      // reports raw focus state, which is what a remote-first UI needs.
      onFocusChange: (value) {
        if (value != _focused) setState(() => _focused = value);
      },
      child: AnimatedSlide(
        offset: Offset(0, _active ? widget.offset / 40 : 0),
        duration: AppMotion.fast,
        curve: AppMotion.spatial,
        child: widget.child,
      ),
    );
  }
}

/// The signature "Continuar viendo" treatment: cards sit rotated in 3D and
/// straighten out as the pointer approaches.
///
/// On touch platforms neither hover nor focus is available, so the cards
/// simply render in their resting perspective. On a television the D-pad
/// provides focus, and the cards straighten as the highlight reaches them.
class SpatialCard extends StatefulWidget {
  const SpatialCard({
    required this.child,
    this.rotationY = -0.26,
    this.rotationX = 0.087,
    this.liftZ = 40,
    this.enabled = true,
    super.key,
  });

  final Widget child;

  /// Radians. The design uses `rotateY(-15deg) rotateX(5deg)`.
  final double rotationY;
  final double rotationX;

  /// `translateZ` applied on hover.
  final double liftZ;

  final bool enabled;

  @override
  State<SpatialCard> createState() => _SpatialCardState();
}

class _SpatialCardState extends State<SpatialCard> {
  bool _hovered = false;
  bool _focused = false;

  /// Hover and focus produce the same lift: a remote control has no pointer,
  /// so focus is the only way the card can signal it is the one that will
  /// respond.
  bool get _active => _hovered || _focused;

  @override
  Widget build(BuildContext context) {
    final active = widget.enabled && _active;

    return FocusableActionDetector(
      enabled: widget.enabled,
      descendantsAreFocusable: true,
      mouseCursor: SystemMouseCursors.click,
      onShowHoverHighlight: (value) {
        if (value != _hovered) setState(() => _hovered = value);
      },
      // NOT `onShowFocusHighlight`: it is gated on Flutter's
      // `FocusHighlightMode`, which starts as `touch` on the Android family
      // (Android TV and Fire TV included) and only flips to `traditional`
      // once a keyboard-shaped event is seen — see
      // FocusableActionDetector's `_canShowHighlight` in
      // packages/flutter/lib/src/widgets/actions.dart. It would stay silent
      // for an autofocused item until some later key press. `onFocusChange`
      // reports raw focus state, which is what a remote-first UI needs.
      onFocusChange: (value) {
        if (value != _focused) setState(() => _focused = value);
      },
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: active ? 1 : 0),
        duration: AppMotion.slow,
        curve: AppMotion.spatial,
        builder: (context, t, child) {
          final matrix = Matrix4.identity()
            // Perspective: 1400px in the design.
            ..setEntry(3, 2, 1 / 1400)
            ..rotateY(widget.rotationY * (1 - t))
            ..rotateX(widget.rotationX * (1 - t))
            ..translateByDouble(0, 0, widget.liftZ * t, 1);
          return Transform(
            transform: matrix,
            alignment: Alignment.center,
            child: child,
          );
        },
        child: widget.child,
      ),
    );
  }
}
