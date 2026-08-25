import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

/// A horizontally scrolling row of cards.
///
/// Two details matter for a media app: the row must be draggable with a mouse
/// on desktop (trackpads alone are not enough for a kiosk-style UI), and it
/// must not clip the hover lift its children apply, hence the vertical
/// breathing room callers pass through [height].
class CarouselRow extends StatelessWidget {
  const CarouselRow({
    required this.height,
    required this.itemCount,
    required this.itemBuilder,
    this.padding = EdgeInsets.zero,
    this.gap = 20,
    this.tvMode = false,
    super.key,
  });

  final double height;
  final int itemCount;
  final IndexedWidgetBuilder itemBuilder;
  final EdgeInsets padding;
  final double gap;

  /// Keeps offscreen cards alive so a D-pad can reach them.
  final bool tvMode;

  @override
  Widget build(BuildContext context) {
    if (itemCount == 0) return const SizedBox.shrink();

    return SizedBox(
      height: height,
      child: ScrollConfiguration(
        behavior: const _DragScrollBehavior(),
        child: FocusTraversalGroup(
          // NOTE: this group does NOT confine D-pad movement. `inDirection`
          // takes its candidates from `currentNode.nearestScope!
          // .traversalDescendants` (focus_traversal.dart:1323) — the nearest
          // FocusScope, not the nearest FocusTraversalGroup. Directional
          // traversal is purely geometric across the scope, and geometry
          // already does the right thing: right lands on the next card in the
          // row, down on the row below. The group earns its place for
          // `next`/`previous` (Tab) ordering, which IS group-aware.
          policy: ReadingOrderTraversalPolicy(),
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: padding,
            clipBehavior: Clip.none,
            // Focus cannot reach a child a lazy list has never built. Extra
            // screens of cards are kept alive on television so a D-pad press
            // always has somewhere to land.
            //
            // If this becomes the bottleneck with very long rows, the fix is
            // for this widget to track its own focused index and drive the
            // ScrollController — see the plan's risk note.
            cacheExtent: tvMode ? 3000 : null,
            itemCount: itemCount,
            separatorBuilder: (context, _) => SizedBox(width: gap),
            itemBuilder: itemBuilder,
          ),
        ),
      ),
    );
  }
}

/// Lets a mouse drag the row, like a touch surface would.
class _DragScrollBehavior extends MaterialScrollBehavior {
  const _DragScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => const {
    PointerDeviceKind.touch,
    PointerDeviceKind.mouse,
    PointerDeviceKind.trackpad,
    PointerDeviceKind.stylus,
  };

  @override
  Widget buildScrollbar(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) =>
      // Horizontal rows read better without a scrollbar; the cards themselves
      // signal that there is more to the right.
      child;
}
