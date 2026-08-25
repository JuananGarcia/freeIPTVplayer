import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_typography.dart';
import '../../core/widgets/focus_ring.dart';
import '../../core/widgets/focusable.dart';
import '../../core/widgets/glass_surface.dart';
import 'app_destination.dart';

/// The floating glass tab bar from the mobile artboards.
///
/// Its signature is the selection pill, which slides between slots on an
/// overshooting curve rather than cross-fading.
class AppTabBar extends StatelessWidget {
  const AppTabBar({
    required this.current,
    required this.onSelect,
    this.destinations = AppDestination.mobileTabs,
    super.key,
  });

  final AppDestination current;
  final ValueChanged<AppDestination> onSelect;
  final List<AppDestination> destinations;

  @override
  Widget build(BuildContext context) {
    // Settings is not a tab; while it is open no pill is shown.
    final index = destinations.indexOf(current);

    return SizedBox(
      height: AppSpacing.tabBarHeight,
      child: GlassSurface(
        radius: AppRadius.bar,
        fill: AppColors.glassRaised,
        borderColor: AppColors.borderStrong,
        shadows: const [
          BoxShadow(
            color: Color(0x99000000),
            blurRadius: 60,
            offset: Offset(0, 22),
          ),
        ],
        child: LayoutBuilder(
          builder: (context, constraints) {
            const padding = 8.0;
            final slotWidth =
                (constraints.maxWidth - padding * 2) / destinations.length;

            return Stack(
              children: [
                if (index >= 0)
                  AnimatedPositioned(
                    duration: AppMotion.pill,
                    curve: AppMotion.overshoot,
                    left: padding + slotWidth * index,
                    top: padding,
                    width: slotWidth,
                    height: AppSpacing.tabBarHeight - padding * 2,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.10),
                        borderRadius: BorderRadius.circular(19),
                        border: Border.all(color: AppColors.borderStrong),
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.cyan.withValues(alpha: 0.22),
                            blurRadius: 26,
                          ),
                        ],
                      ),
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.all(padding),
                  child: Row(
                    children: [
                      for (final destination in destinations)
                        Expanded(
                          child: _Tab(
                            destination: destination,
                            selected: destination == current,
                            onTap: () => onSelect(destination),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _Tab extends StatelessWidget {
  const _Tab({
    required this.destination,
    required this.selected,
    required this.onTap,
  });

  final AppDestination destination;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Focusable(
    onTap: onTap,
    builder: (context, state) => Semantics(
      button: true,
      selected: selected,
      label: destination.label,
      child: FocusRing(
        visible: state.focused,
        radius: AppRadius.navItem,
        child: AnimatedDefaultTextStyle(
          duration: AppMotion.normal,
          style: AppType.body(
            size: 9.5,
            weight: FontWeight.w500,
            height: 1,
            color: selected
                ? AppColors.foregroundStrong
                : Colors.white.withValues(alpha: 0.4),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AnimatedScale(
                scale: selected ? 1.0 : 0.94,
                duration: AppMotion.normal,
                curve: AppMotion.spatial,
                child: Icon(
                  selected ? destination.selectedIcon : destination.icon,
                  size: 19,
                  color: selected
                      ? AppColors.foregroundStrong
                      : Colors.white.withValues(alpha: 0.4),
                ),
              ),
              const SizedBox(height: 4),
              Text(destination.label),
            ],
          ),
        ),
      ),
    ),
  );
}
