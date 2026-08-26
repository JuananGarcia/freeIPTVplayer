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
    return Focus(
      // Observe only. This widget wraps content that is itself the focus
      // stop — a Focusable card, a button — so being a stop as well would
      // make a D-pad need two presses to move past one element.
      // FocusableActionDetector cannot do this: its canRequestFocus is not
      // settable by the caller. It resolves to `widget.enabled`
      // (actions.dart:1342-1345) because this app never sets
      // MediaQueryData.navigationMode and Flutter's default is
      // NavigationMode.traditional, with no platform auto-detection — so an
      // enabled one is always a stop of its own.
      canRequestFocus: false,
      skipTraversal: true,
      // Invoked with focusNode.hasFocus, which is true when focus is on this
      // node OR any descendant (focus_scope.dart:686) — which is the
      // semantics wanted here.
      onFocusChange: (value) {
        if (value != _focused) setState(() => _focused = value);
      },
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: AnimatedScale(
          scale: _active ? widget.scale : 1.0,
          duration: widget.duration,
          curve: AppMotion.spatial,
          child: widget.child,
        ),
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
    return Focus(
      // Observe only. This widget wraps content that is itself the focus
      // stop — a Focusable card, a button — so being a stop as well would
      // make a D-pad need two presses to move past one element.
      // FocusableActionDetector cannot do this: its canRequestFocus is not
      // settable by the caller. It resolves to `widget.enabled`
      // (actions.dart:1342-1345) because this app never sets
      // MediaQueryData.navigationMode and Flutter's default is
      // NavigationMode.traditional, with no platform auto-detection — so an
      // enabled one is always a stop of its own.
      canRequestFocus: false,
      skipTraversal: true,
      // Invoked with focusNode.hasFocus, which is true when focus is on this
      // node OR any descendant (focus_scope.dart:686) — which is the
      // semantics wanted here.
      onFocusChange: (value) {
        if (value != _focused) setState(() => _focused = value);
      },
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: AnimatedSlide(
          offset: Offset(0, _active ? widget.offset / 40 : 0),
          duration: AppMotion.fast,
          curve: AppMotion.spatial,
          child: widget.child,
        ),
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

    return Focus(
      // Observe only. This widget wraps content that is itself the focus
      // stop — a Focusable card, a button — so being a stop as well would
      // make a D-pad need two presses to move past one element.
      // FocusableActionDetector cannot do this: its canRequestFocus is not
      // settable by the caller. It resolves to `widget.enabled`
      // (actions.dart:1342-1345) because this app never sets
      // MediaQueryData.navigationMode and Flutter's default is
      // NavigationMode.traditional, with no platform auto-detection — so an
      // enabled one is always a stop of its own.
      canRequestFocus: false,
      skipTraversal: true,
      // Invoked with focusNode.hasFocus, which is true when focus is on this
      // node OR any descendant (focus_scope.dart:686) — which is the
      // semantics wanted here.
      onFocusChange: (value) {
        if (value != _focused) setState(() => _focused = value);
      },
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: widget.enabled ? (_) => setState(() => _hovered = true) : null,
        onExit: widget.enabled ? (_) => setState(() => _hovered = false) : null,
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
      ),
    );
  }
}
