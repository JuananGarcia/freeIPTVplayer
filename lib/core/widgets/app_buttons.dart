import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import '../theme/app_typography.dart';
import 'focus_ring.dart';
import 'focusable.dart';
import 'glass_surface.dart';
import 'hover_scale.dart';

/// The incandescent amber primary action ("Ver ahora", "Reproducir").
class AmberButton extends StatefulWidget {
  const AmberButton({
    required this.label,
    required this.onPressed,
    this.icon = Icons.play_arrow_rounded,
    this.compact = false,
    super.key,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;

  /// Smaller variant used inside VOD cards.
  final bool compact;

  @override
  State<AmberButton> createState() => _AmberButtonState();
}

class _AmberButtonState extends State<AmberButton> {
  // `InkWell` below is already a focus stop of its own — this only observes
  // it to drive the ring, exactly like `HoverLift`/`HoverScale` observe for
  // their lift animation. Wrapping the InkWell in `Focusable` as well would
  // give one button two focus stops.
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final horizontal = widget.compact ? 18.0 : 26.0;
    final vertical = widget.compact ? 10.0 : 14.0;
    final fontSize = widget.compact ? 14.0 : 15.0;
    final icon = widget.icon;

    return HoverLift(
      enabled: widget.onPressed != null,
      child: Focus(
        canRequestFocus: false,
        skipTraversal: true,
        onFocusChange: (value) {
          if (value != _focused) setState(() => _focused = value);
        },
        child: Semantics(
          button: true,
          label: widget.label,
          child: FocusRing(
            visible: _focused,
            radius: AppRadius.button,
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: widget.onPressed,
                borderRadius: BorderRadius.circular(widget.compact ? 13 : 16),
                child: Ink(
                  decoration: BoxDecoration(
                    gradient: AppColors.amberGradient,
                    borderRadius: BorderRadius.circular(widget.compact ? 13 : 16),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.amberGlow(widget.compact ? 0.35 : 0.38),
                        blurRadius: widget.compact ? 30 : 40,
                        offset: Offset(0, widget.compact ? 10 : 14),
                      ),
                    ],
                  ),
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(
                      icon == null ? horizontal : horizontal - 6,
                      vertical,
                      horizontal,
                      vertical,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (icon != null) ...[
                          Icon(icon, size: widget.compact ? 15 : 17, color: AppColors.onAmber),
                          const SizedBox(width: 9),
                        ],
                        // `Flexible` rather than a bare `Text`: `FocusRing`
                        // insets its child by the ring's border width (a
                        // `BoxDecoration`'s `padding` getter returns
                        // `border.dimensions`, so `Container`/
                        // `AnimatedContainer` really do shrink the space
                        // given to their child by that border — it is not
                        // paint-only). That costs a few pixels the old,
                        // unwrapped button never had to give up, and on a
                        // narrow compact hero this button is already fit to
                        // the available width with near-zero slack during
                        // the one transient frame where the surrounding
                        // `CustomScrollView` is still resolving the newly
                        // inserted hero sliver. `Flexible` + a clip lets that
                        // single frame shave a hairline off the label
                        // instead of asserting a `RenderFlex` overflow; the
                        // settled layout has ample room and is unaffected.
                        Flexible(
                          child: Text(
                            widget.label,
                            maxLines: 1,
                            softWrap: false,
                            overflow: TextOverflow.clip,
                            style: AppType.body(
                              size: fontSize,
                              weight: FontWeight.w600,
                              height: 1.1,
                              color: AppColors.onAmber,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The secondary glass action next to the amber one ("Mi lista", "Tráiler").
class GhostButton extends StatelessWidget {
  const GhostButton({
    required this.label,
    required this.onPressed,
    this.icon,
    super.key,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => Focusable(
    enabled: onPressed != null,
    onTap: () => onPressed?.call(),
    builder: (context, state) => Semantics(
      button: true,
      label: label,
      child: FocusRing(
        visible: state.focused,
        radius: AppRadius.button,
        child: AnimatedContainer(
          duration: AppMotion.fast,
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
          decoration: BoxDecoration(
            color: state.active
                ? AppColors.glassChipHover
                : AppColors.glassChip,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.borderStrong),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(
                  icon,
                  size: 16,
                  color: Colors.white.withValues(alpha: 0.88),
                ),
                const SizedBox(width: 9),
              ],
              // `Flexible` + a clip: `FocusRing` insets its child by the
              // ring's border width (see the note on `AmberButton`), which
              // can shave a couple of pixels off an already snug label
              // during a transient layout pass. Harmless once settled.
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.clip,
                  style: AppType.body(
                    size: 15,
                    weight: FontWeight.w500,
                    height: 1.1,
                    color: Colors.white.withValues(alpha: 0.88),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// A square glass icon button — the player's transport controls.
class GlassIconButton extends StatelessWidget {
  const GlassIconButton({
    required this.icon,
    required this.onPressed,
    this.size = 44,
    this.iconSize = 18,
    this.tooltip,
    this.autofocus = false,
    super.key,
  });

  final IconData icon;
  final VoidCallback? onPressed;
  final double size;
  final double iconSize;
  final String? tooltip;
  final bool autofocus;

  @override
  Widget build(BuildContext context) {
    final button = Focusable(
      enabled: onPressed != null,
      autofocus: autofocus,
      onTap: () => onPressed?.call(),
      builder: (context, state) => FocusRing(
        visible: state.focused,
        radius: Radius.circular(size * 0.32),
        child: AnimatedContainer(
          duration: AppMotion.fast,
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: state.active
                ? AppColors.glassChipHover
                : AppColors.glassChip,
            borderRadius: BorderRadius.circular(size * 0.32),
            border: Border.all(color: AppColors.borderSubtle),
          ),
          child: Icon(
            icon,
            size: iconSize,
            color: Colors.white.withValues(alpha: 0.82),
          ),
        ),
      ),
    );

    if (tooltip == null) return button;
    return Tooltip(message: tooltip!, child: button);
  }
}

/// The big amber play/pause square at the centre of the player controls.
class AmberPlayButton extends StatelessWidget {
  const AmberPlayButton({
    required this.isPlaying,
    required this.onPressed,
    this.size = 60,
    this.autofocus = false,
    super.key,
  });

  final bool isPlaying;
  final VoidCallback onPressed;
  final double size;

  /// Set on the player's own transport bar so focus lands here when the
  /// controls wake — the one control a remote user always expects to reach
  /// first.
  final bool autofocus;

  @override
  // `HoverScale` must stay the ancestor of `Focusable`: it only observes
  // descendant focus (`hasFocus` is true for the node itself OR any
  // descendant), so putting it inside `Focusable`'s builder instead would
  // mean the lift never reacts to the D-pad.
  Widget build(BuildContext context) => HoverScale(
    scale: 1.05,
    child: Focusable(
      autofocus: autofocus,
      onTap: onPressed,
      builder: (context, state) => Semantics(
        button: true,
        label: isPlaying ? 'Pausar' : 'Reproducir',
        child: FocusRing(
          visible: state.focused,
          radius: Radius.circular(size * 0.33),
          child: Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              gradient: AppColors.amberGradient,
              borderRadius: BorderRadius.circular(size * 0.33),
              boxShadow: [
                BoxShadow(
                  color: AppColors.amberGlow(0.45),
                  blurRadius: 44,
                  offset: const Offset(0, 16),
                ),
              ],
            ),
            child: Icon(
              isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
              size: size * 0.45,
              color: AppColors.onAmber,
            ),
          ),
        ),
      ),
    ),
  );
}

/// The small amber play affordance that slides in on a channel row's hover.
///
/// Used both as a standalone action (the row's dedicated play control) and as
/// a decorative echo next to a card that is already itself a focus stop — in
/// the latter case the caller wraps it in `ExcludeFocus` so a D-pad does not
/// stop twice on the same action.
class AmberPlayChip extends StatelessWidget {
  const AmberPlayChip({required this.onPressed, this.size = 34, super.key});

  final VoidCallback onPressed;
  final double size;

  @override
  Widget build(BuildContext context) => Focusable(
    onTap: onPressed,
    builder: (context, state) => Semantics(
      button: true,
      label: 'Reproducir',
      child: FocusRing(
        visible: state.focused,
        radius: Radius.circular(size * 0.32),
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            gradient: AppColors.amberGradient,
            borderRadius: BorderRadius.circular(size * 0.32),
            boxShadow: [
              BoxShadow(
                color: AppColors.amberGlow(0.40),
                blurRadius: 20,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Icon(
            Icons.play_arrow_rounded,
            size: size * 0.5,
            color: AppColors.onAmber,
          ),
        ),
      ),
    ),
  );
}

/// The design's pill filter chip: amber gradient when active, glass at rest.
class FilterPill extends StatelessWidget {
  const FilterPill({
    required this.label,
    required this.selected,
    required this.onTap,
    this.count,
    super.key,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  /// Optional trailing count, rendered dimmer than the label.
  final int? count;

  @override
  Widget build(BuildContext context) => Focusable(
    onTap: onTap,
    builder: (context, state) => Semantics(
      button: true,
      selected: selected,
      label: label,
      child: FocusRing(
        visible: state.focused,
        radius: AppRadius.pill,
        child: AnimatedContainer(
          duration: AppMotion.normal,
          curve: AppMotion.spatial,
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
          decoration: BoxDecoration(
            gradient: selected ? AppColors.amberGradient : null,
            color: selected
                ? null
                : (state.active
                      ? AppColors.glassChipHover
                      : Colors.white.withValues(alpha: 0.05)),
            borderRadius: const BorderRadius.all(AppRadius.pill),
            border: Border.all(
              color: selected
                  ? AppColors.amberLight.withValues(alpha: 0.5)
                  : AppColors.borderSubtle,
            ),
            boxShadow: selected
                ? [
                    BoxShadow(
                      color: AppColors.amberGlow(0.36),
                      blurRadius: 26,
                      offset: const Offset(0, 8),
                    ),
                  ]
                : null,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              // `Flexible` + a clip: see the note on `AmberButton` — `FocusRing`
              // insets its child by the ring's border width, which can shave a
              // couple of pixels off an already snug label during a transient
              // layout pass. Harmless once settled.
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.clip,
                  style: AppType.body(
                    size: 14,
                    weight: FontWeight.w500,
                    height: 1.1,
                    color: selected
                        ? AppColors.onAmber
                        : Colors.white.withValues(alpha: 0.68),
                  ),
                ),
              ),
              if (count != null) ...[
                const SizedBox(width: 8),
                Text(
                  '$count',
                  style: AppType.mono(
                    size: 10,
                    color: selected
                        ? AppColors.onAmber.withValues(alpha: 0.65)
                        : Colors.white.withValues(alpha: 0.35),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    ),
  );
}

/// The smaller monospaced language chip, cyan when active.
class LanguagePill extends StatelessWidget {
  const LanguagePill({
    required this.label,
    required this.selected,
    required this.onTap,
    super.key,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Focusable(
    onTap: onTap,
    builder: (context, state) => Semantics(
      button: true,
      selected: selected,
      label: 'Idioma $label',
      child: FocusRing(
        visible: state.focused,
        radius: AppRadius.chipSmall,
        child: AnimatedContainer(
          duration: AppMotion.fast,
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 6),
          decoration: BoxDecoration(
            color: selected
                ? AppColors.cyan.withValues(alpha: 0.14)
                : Colors.white.withValues(alpha: 0.04),
            borderRadius: const BorderRadius.all(AppRadius.chipSmall),
            border: Border.all(
              color: selected
                  ? AppColors.cyan.withValues(alpha: 0.45)
                  : AppColors.borderSubtle,
            ),
          ),
          child: Text(
            label,
            style: AppType.mono(
              size: 11,
              letterSpacingEm: 0.1,
              color: selected
                  ? AppColors.cyanBright
                  : Colors.white.withValues(alpha: 0.45),
            ),
          ),
        ),
      ),
    ),
  );
}

/// The `En directo` badge: amber-tinted, uppercase, monospaced.
class LiveBadge extends StatelessWidget {
  const LiveBadge({this.label = 'En directo', super.key});

  final String label;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    decoration: BoxDecoration(
      color: AppColors.amberDeep.withValues(alpha: 0.16),
      borderRadius: BorderRadius.circular(6),
      border: Border.all(color: AppColors.amberDeep.withValues(alpha: 0.35)),
    ),
    child: Text(
      label.toUpperCase(),
      style: AppType.mono(
        size: 10,
        letterSpacingEm: 0.22,
        color: AppColors.amberSoft,
      ),
    ),
  );
}

/// Small uppercase monospaced caption — the design's ubiquitous metadata line.
class MonoLabel extends StatelessWidget {
  const MonoLabel(
    this.text, {
    this.size = 11,
    this.color,
    this.letterSpacingEm = 0.16,
    super.key,
  });

  final String text;
  final double size;
  final Color? color;
  final double letterSpacingEm;

  @override
  Widget build(BuildContext context) => Text(
    text.toUpperCase(),
    style: AppType.mono(
      size: size,
      letterSpacingEm: letterSpacingEm,
      color: color ?? AppColors.foregroundGhost,
    ),
  );
}

/// Section header used above every carousel: title left, action right.
class SectionHeader extends StatelessWidget {
  const SectionHeader({
    required this.title,
    this.trailing,
    this.onTrailingTap,
    this.titleSize = 22,
    super.key,
  });

  final String title;
  final String? trailing;
  final VoidCallback? onTrailingTap;
  final double titleSize;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.baseline,
    textBaseline: TextBaseline.alphabetic,
    children: [
      Flexible(
        child: Text(
          title,
          style: AppType.display(
            size: titleSize,
            weight: FontWeight.w500,
            letterSpacingEm: -0.02,
          ),
          overflow: TextOverflow.ellipsis,
        ),
      ),
      const Spacer(),
      if (trailing != null)
        if (onTrailingTap == null)
          MonoLabel(trailing!, size: 11)
        else
          Focusable(
            onTap: onTrailingTap!,
            builder: (context, state) => FocusRing(
              visible: state.focused,
              radius: AppRadius.chipSmall,
              child: MonoLabel(trailing!, size: 11),
            ),
          ),
    ],
  );
}

/// A glass container used behind lists and tables.
class PanelSurface extends StatelessWidget {
  const PanelSurface({required this.child, this.padding, super.key});

  final Widget child;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) => GlassSurface(
    radius: AppRadius.panelSmall,
    padding: padding,
    highlightTop: false,
    child: child,
  );
}
