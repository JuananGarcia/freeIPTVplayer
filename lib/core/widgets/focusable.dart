import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// The interaction state a [Focusable] hands to its builder.
class InteractionState {
  const InteractionState({required this.hovered, required this.focused});

  final bool hovered;
  final bool focused;

  /// Whether the child should render its raised / highlighted treatment.
  ///
  /// Hover and focus collapse into one flag on purpose: the design has a
  /// single "lifted" look, and a remote control produces focus exactly where
  /// a mouse produces hover.
  bool get active => hovered || focused;
}

/// Makes anything tappable also reachable and activatable with a D-pad.
///
/// Built on [FocusableActionDetector], the only primitive that reports hover
/// and focus and binds activation keys in one place. A bare [GestureDetector]
/// takes no part in focus traversal at all, which is why a remote could not
/// reach a single card before this existed.
class Focusable extends StatefulWidget {
  const Focusable({
    required this.onTap,
    required this.builder,
    this.autofocus = false,
    this.focusNode,
    this.enabled = true,
    this.mouseCursor = SystemMouseCursors.click,
    super.key,
  });

  final VoidCallback onTap;

  /// Renders the child from the current interaction state.
  final Widget Function(BuildContext context, InteractionState state) builder;

  final bool autofocus;
  final FocusNode? focusNode;
  final bool enabled;
  final MouseCursor mouseCursor;

  @override
  State<Focusable> createState() => _FocusableState();
}

class _FocusableState extends State<Focusable> {
  bool _hovered = false;
  bool _focused = false;
  FocusNode? _internalNode;

  /// The node is owned here rather than left to [FocusableActionDetector] so
  /// that a pointer tap can move focus onto what was tapped. Without it the
  /// next D-pad press continues from wherever focus was left, which reads as
  /// the highlight jumping somewhere the user is not looking.
  FocusNode get _node =>
      widget.focusNode ??
      (_internalNode ??= FocusNode(debugLabel: 'Focusable'));

  @override
  void dispose() {
    _internalNode?.dispose();
    super.dispose();
  }

  void _activate() {
    if (!widget.enabled) return;
    _node.requestFocus();
    widget.onTap();
  }

  @override
  Widget build(BuildContext context) {
    final state = InteractionState(hovered: _hovered, focused: _focused);

    return FocusableActionDetector(
      enabled: widget.enabled,
      autofocus: widget.autofocus,
      focusNode: _node,
      mouseCursor: widget.mouseCursor,
      onShowHoverHighlight: (value) {
        if (value != _hovered) setState(() => _hovered = value);
      },
      // `onShowFocusHighlight` is gated by Flutter's `FocusHighlightMode`,
      // which starts as `touch` on Android/iOS/Fuchsia and only flips to
      // `traditional` after a keyboard-shaped event is seen — so it would
      // stay silent for an autofocused item, or a tap, until some later key
      // press. `onFocusChange` reports the raw focus state instead, which is
      // what a remote-first UI needs: the ring must show from frame one, not
      // only once Flutter infers "traditional" navigation is in play.
      onFocusChange: (value) {
        if (value != _focused) setState(() => _focused = value);
      },
      // `select` is what an Android TV or Fire TV remote sends for the D-pad
      // centre; the rest cover keyboards.
      shortcuts: const {
        SingleActivator(LogicalKeyboardKey.select): ActivateIntent(),
        SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
        SingleActivator(LogicalKeyboardKey.numpadEnter): ActivateIntent(),
        SingleActivator(LogicalKeyboardKey.space): ActivateIntent(),
      },
      actions: {
        ActivateIntent: CallbackAction<ActivateIntent>(
          onInvoke: (_) {
            widget.onTap();
            return null;
          },
        ),
      },
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.enabled ? _activate : null,
        child: widget.builder(context, state),
      ),
    );
  }
}
