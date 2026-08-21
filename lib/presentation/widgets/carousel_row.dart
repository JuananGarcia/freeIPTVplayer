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
    super.key,
  });

  final double height;
  final int itemCount;
  final IndexedWidgetBuilder itemBuilder;
  final EdgeInsets padding;
  final double gap;

  @override
  Widget build(BuildContext context) {
    if (itemCount == 0) return const SizedBox.shrink();

    return SizedBox(
      height: height,
      child: ScrollConfiguration(
        behavior: const _DragScrollBehavior(),
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: padding,
          clipBehavior: Clip.none,
          itemCount: itemCount,
          separatorBuilder: (context, _) => SizedBox(width: gap),
          itemBuilder: itemBuilder,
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
