import 'dart:ui';

import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_typography.dart';
import '../../core/widgets/app_mark.dart';
import '../../core/widgets/focus_ring.dart';
import '../../core/widgets/focusable.dart';
import 'app_destination.dart';

/// The 80 px glass sidebar from the desktop artboard.
///
/// Each item is a 48 px rounded square; the active one gains a translucent
/// fill and a glowing cyan dot on its right edge.
class AppRail extends StatelessWidget {
  const AppRail({
    required this.current,
    required this.onSelect,
    required this.onSearch,
    this.tv = false,
    super.key,
  });

  final AppDestination current;
  final ValueChanged<AppDestination> onSelect;
  final VoidCallback onSearch;

  /// Television emphasis for the focus ring.
  final bool tv;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: AppSpacing.railWidth,
    child: ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: AppColors.glassRail,
            border: Border(
              right: BorderSide(color: Colors.white.withValues(alpha: 0.07)),
            ),
          ),
          // This group orders `next`/`previous` (Tab) traversal within the
          // rail — that path IS group-aware, via `_sortAllDescendants`.
          //
          // It does NOT confine D-pad movement: `inDirection` takes its
          // candidates from `currentNode.nearestScope!.traversalDescendants`
          // (focus_traversal.dart:1323), the nearest `FocusScope`, not the
          // nearest group. Directional traversal is purely geometric across
          // the scope — which already behaves correctly here, because the
          // rail is a vertical strip: down lands on the item below, right
          // leaves the rail toward the content.
          child: FocusTraversalGroup(
            policy: ReadingOrderTraversalPolicy(),
            child: Column(
              children: [
                const SizedBox(height: 20),
                const AppMark(),
                const SizedBox(height: 20),
                for (final destination in [
                  AppDestination.home,
                  AppDestination.channels,
                  AppDestination.vod,
                  AppDestination.favorites,
                ])
                  _RailItem(
                    destination: destination,
                    selected: current == destination,
                    onTap: () => onSelect(destination),
                    tv: tv,
                  ),
                const SizedBox(height: 10),
                Container(
                  width: 26,
                  height: 1,
                  color: Colors.white.withValues(alpha: 0.09),
                ),
                const SizedBox(height: 10),
                _RailIcon(
                  icon: Icons.search_rounded,
                  tooltip: 'Buscar',
                  onTap: onSearch,
                  tv: tv,
                ),
                _RailItem(
                  destination: AppDestination.settings,
                  selected: current == AppDestination.settings,
                  onTap: () => onSelect(AppDestination.settings),
                  tv: tv,
                ),
                const Spacer(),
                const _RailAvatar(),
                const SizedBox(height: 22),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class _RailItem extends StatefulWidget {
  const _RailItem({
    required this.destination,
    required this.selected,
    required this.onTap,
    required this.tv,
  });

  final AppDestination destination;
  final bool selected;
  final VoidCallback onTap;
  final bool tv;

  @override
  State<_RailItem> createState() => _RailItemState();
}

class _RailItemState extends State<_RailItem> {
  @override
  Widget build(BuildContext context) {
    final selected = widget.selected;

    // `FocusRing`'s border is real outward padding rather than paint (see
    // [FocusRing.borderWidth]), so the slot has to be as tall as the square
    // plus the ring. Under a bare 48 the `Stack`'s loosened height cap
    // squeezed the design's 48 x 48 rounded square down to 48 x 45 — 48 x 43
    // with the thicker television ring.
    final ringInset = widget.tv ? FocusRing.strongInset : FocusRing.inset;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Tooltip(
        message: widget.destination.label,
        preferBelow: false,
        child: Semantics(
          button: true,
          selected: selected,
          label: widget.destination.label,
          child: Focusable(
            onTap: widget.onTap,
            builder: (context, state) => SizedBox(
              width: 60,
              height: 48 + ringInset,
              // `Clip.none`: a `Stack` clips to its own bounds by default
              // (basic.dart:4709), which cut away nearly all of the strong
              // ring's halo — and that halo is the only thing that makes focus
              // legible at three metres, which is exactly the surface a remote
              // user visits most.
              child: Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.center,
                children: [
                  FocusRing(
                    visible: state.focused,
                    radius: AppRadius.navItem,
                    strong: widget.tv,
                    child: AnimatedContainer(
                      duration: AppMotion.normal,
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: selected
                            ? AppColors.glassSelected
                            : (state.active
                                  ? Colors.white.withValues(alpha: 0.05)
                                  : Colors.transparent),
                        borderRadius: const BorderRadius.all(
                          AppRadius.navItem,
                        ),
                        border: Border.all(
                          color: selected
                              ? AppColors.borderStrong
                              : Colors.transparent,
                        ),
                      ),
                      child: Icon(
                        selected
                            ? widget.destination.selectedIcon
                            : widget.destination.icon,
                        size: 21,
                        color: selected
                            ? AppColors.foregroundStrong
                            : Colors.white.withValues(
                                alpha: state.active ? 0.7 : 0.42,
                              ),
                      ),
                    ),
                  ),
                  // The glowing cyan presence dot on the right edge.
                  Positioned(
                    right: 0,
                    child: AnimatedOpacity(
                      opacity: selected ? 1 : 0,
                      duration: AppMotion.normal,
                      child: Container(
                        width: 5,
                        height: 5,
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          color: AppColors.cyan,
                          boxShadow: [
                            BoxShadow(color: AppColors.cyan, blurRadius: 12),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RailIcon extends StatefulWidget {
  const _RailIcon({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    required this.tv,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final bool tv;

  @override
  State<_RailIcon> createState() => _RailIconState();
}

class _RailIconState extends State<_RailIcon> {
  @override
  Widget build(BuildContext context) => Tooltip(
    message: widget.tooltip,
    preferBelow: false,
    child: Focusable(
      onTap: widget.onTap,
      builder: (context, state) => FocusRing(
        visible: state.focused,
        radius: AppRadius.navItem,
        strong: widget.tv,
        child: SizedBox(
          width: 48,
          height: 48,
          child: Icon(
            widget.icon,
            size: 21,
            color: Colors.white.withValues(alpha: state.active ? 0.85 : 0.4),
          ),
        ),
      ),
    ),
  );
}

class _RailAvatar extends StatelessWidget {
  const _RailAvatar();

  @override
  Widget build(BuildContext context) => Container(
    width: 34,
    height: 34,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: 0.08),
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: AppColors.borderStrong),
    ),
    child: Text(
      'MR',
      style: AppType.body(
        size: 12,
        weight: FontWeight.w600,
        height: 1,
        color: Colors.white.withValues(alpha: 0.75),
      ),
    ),
  );
}
