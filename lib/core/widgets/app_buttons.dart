import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import '../theme/app_typography.dart';
import 'glass_surface.dart';
import 'hover_scale.dart';

/// The incandescent amber primary action ("Ver ahora", "Reproducir").
class AmberButton extends StatelessWidget {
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
  Widget build(BuildContext context) {
    final horizontal = compact ? 18.0 : 26.0;
    final vertical = compact ? 10.0 : 14.0;
    final fontSize = compact ? 14.0 : 15.0;

    return HoverLift(
      enabled: onPressed != null,
      child: Semantics(
        button: true,
        label: label,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onPressed,
            borderRadius: BorderRadius.circular(compact ? 13 : 16),
            child: Ink(
              decoration: BoxDecoration(
                gradient: AppColors.amberGradient,
                borderRadius: BorderRadius.circular(compact ? 13 : 16),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.amberGlow(compact ? 0.35 : 0.38),
                    blurRadius: compact ? 30 : 40,
                    offset: Offset(0, compact ? 10 : 14),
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
                      Icon(icon, size: compact ? 15 : 17, color: AppColors.onAmber),
                      const SizedBox(width: 9),
                    ],
                    Text(
                      label,
                      style: AppType.body(
                        size: fontSize,
                        weight: FontWeight.w600,
                        height: 1.1,
                        color: AppColors.onAmber,
                      ),
                    ),
                  ],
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
class GhostButton extends StatefulWidget {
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
  State<GhostButton> createState() => _GhostButtonState();
}

class _GhostButtonState extends State<GhostButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: widget.label,
    child: MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onPressed,
        child: AnimatedContainer(
          duration: AppMotion.fast,
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
          decoration: BoxDecoration(
            color: _hovered
                ? AppColors.glassChipHover
                : AppColors.glassChip,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.borderStrong),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (widget.icon != null) ...[
                Icon(
                  widget.icon,
                  size: 16,
                  color: Colors.white.withValues(alpha: 0.88),
                ),
                const SizedBox(width: 9),
              ],
              Text(
                widget.label,
                style: AppType.body(
                  size: 15,
                  weight: FontWeight.w500,
                  height: 1.1,
                  color: Colors.white.withValues(alpha: 0.88),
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
class GlassIconButton extends StatefulWidget {
  const GlassIconButton({
    required this.icon,
    required this.onPressed,
    this.size = 44,
    this.iconSize = 18,
    this.tooltip,
    super.key,
  });

  final IconData icon;
  final VoidCallback? onPressed;
  final double size;
  final double iconSize;
  final String? tooltip;

  @override
  State<GlassIconButton> createState() => _GlassIconButtonState();
}

class _GlassIconButtonState extends State<GlassIconButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final button = MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onPressed,
        child: AnimatedContainer(
          duration: AppMotion.fast,
          width: widget.size,
          height: widget.size,
          decoration: BoxDecoration(
            color: _hovered
                ? AppColors.glassChipHover
                : AppColors.glassChip,
            borderRadius: BorderRadius.circular(widget.size * 0.32),
            border: Border.all(color: AppColors.borderSubtle),
          ),
          child: Icon(
            widget.icon,
            size: widget.iconSize,
            color: Colors.white.withValues(alpha: 0.82),
          ),
        ),
      ),
    );

    if (widget.tooltip == null) return button;
    return Tooltip(message: widget.tooltip!, child: button);
  }
}

/// The big amber play/pause square at the centre of the player controls.
class AmberPlayButton extends StatelessWidget {
  const AmberPlayButton({
    required this.isPlaying,
    required this.onPressed,
    this.size = 60,
    super.key,
  });

  final bool isPlaying;
  final VoidCallback onPressed;
  final double size;

  @override
  Widget build(BuildContext context) => HoverScale(
    scale: 1.05,
    child: Semantics(
      button: true,
      label: isPlaying ? 'Pausar' : 'Reproducir',
      child: GestureDetector(
        onTap: onPressed,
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
  );
}

/// The small amber play affordance that slides in on a channel row's hover.
class AmberPlayChip extends StatelessWidget {
  const AmberPlayChip({required this.onPressed, this.size = 34, super.key});

  final VoidCallback onPressed;
  final double size;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: 'Reproducir',
    child: GestureDetector(
      onTap: onPressed,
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
  );
}

/// The design's pill filter chip: amber gradient when active, glass at rest.
class FilterPill extends StatefulWidget {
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
  State<FilterPill> createState() => _FilterPillState();
}

class _FilterPillState extends State<FilterPill> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final selected = widget.selected;

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: Semantics(
        button: true,
        selected: selected,
        label: widget.label,
        child: GestureDetector(
          onTap: widget.onTap,
          child: AnimatedContainer(
            duration: AppMotion.normal,
            curve: AppMotion.spatial,
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
            decoration: BoxDecoration(
              gradient: selected ? AppColors.amberGradient : null,
              color: selected
                  ? null
                  : (_hovered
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
                Text(
                  widget.label,
                  style: AppType.body(
                    size: 14,
                    weight: FontWeight.w500,
                    height: 1.1,
                    color: selected
                        ? AppColors.onAmber
                        : Colors.white.withValues(alpha: 0.68),
                  ),
                ),
                if (widget.count != null) ...[
                  const SizedBox(width: 8),
                  Text(
                    '${widget.count}',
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
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    label: 'Idioma $label',
    child: MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onTap,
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
        MouseRegion(
          cursor: onTrailingTap == null
              ? MouseCursor.defer
              : SystemMouseCursors.click,
          child: GestureDetector(
            onTap: onTrailingTap,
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
