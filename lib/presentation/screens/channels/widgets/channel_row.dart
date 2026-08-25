import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/artwork.dart';
import '../../../../core/widgets/app_buttons.dart';
import '../../../../core/widgets/focus_ring.dart';
import '../../../../core/widgets/focusable.dart';
import '../../../../domain/entities/channel_entity.dart';

/// One row of the channel table.
///
/// The design's hover behaviour is specific: the whole row tints, and the
/// amber play chip fades in while sliding 6 px left into place.
///
/// The row has two actions — play and favourite — so per the multi-action
/// rule (matching `LeadCard`, Task 7) the row itself is not a focus stop:
/// only `AmberPlayChip` and `_FavoriteToggle` are. The row's own `Focus` here
/// is observe-only, purely to drive the hover/focus tint.
class ChannelListRow extends StatefulWidget {
  const ChannelListRow({
    required this.channel,
    required this.onPlay,
    required this.onToggleFavorite,
    this.compact = false,
    super.key,
  });

  final ChannelEntity channel;
  final VoidCallback onPlay;
  final VoidCallback onToggleFavorite;

  /// Mobile layout: no group/quality columns, always-visible play chip.
  final bool compact;

  @override
  State<ChannelListRow> createState() => _ChannelListRowState();
}

class _ChannelListRowState extends State<ChannelListRow> {
  bool _hovered = false;
  bool _focused = false;

  /// Hover and focus produce the same tint: a remote control has no
  /// pointer, and this also means the row lights up when the D-pad lands on
  /// either of its two real focus stops (the play chip or the favourite
  /// toggle), since `Focus.onFocusChange` fires for focus anywhere in the
  /// subtree, not just this node.
  bool get _active => _hovered || _focused;

  @override
  Widget build(BuildContext context) {
    final channel = widget.channel;
    final showAction = widget.compact || _active;

    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onFocusChange: (value) {
        if (value != _focused) setState(() => _focused = value);
      },
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        // The row itself is not a focus stop (see class doc), but it must
        // stay tappable: this GestureDetector is a plain mouse/touch handler,
        // not a focus stop, so it does not add a D-pad stop. Do not remove
        // this in a future cleanup — without it, clicking/tapping anywhere
        // in the row does nothing and the user must hover to reveal and aim
        // at the small play chip instead. `AmberPlayChip.onPressed` and
        // `_FavoriteToggle.onTap` are descendants, so the gesture arena
        // resolves in their favour when the tap lands on them.
        child: GestureDetector(
          onTap: widget.onPlay,
          behavior: HitTestBehavior.opaque,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: EdgeInsets.symmetric(
              horizontal: widget.compact ? 16 : 20,
              vertical: 11,
            ),
            decoration: BoxDecoration(
              color: _active
                  ? Colors.white.withValues(alpha: 0.055)
                  : Colors.transparent,
              border: Border(
                bottom: BorderSide(
                  color: Colors.white.withValues(alpha: 0.045),
                ),
              ),
            ),
            child: Row(
              children: [
                ChannelLogo(
                  logoUrl: channel.logoUrl,
                  monogram: channel.monogram,
                  seed: channel.name,
                ),
                SizedBox(width: widget.compact ? 13 : 16),

                Expanded(
                  flex: widget.compact ? 1 : 16,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        channel.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppType.body(
                          size: widget.compact ? 14 : 15,
                          weight: FontWeight.w500,
                          height: 1.2,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        channel.rawGroupTitle ?? channel.category.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppType.body(
                          size: widget.compact ? 11.5 : 12.5,
                          height: 1.2,
                          color: AppColors.foregroundFaint,
                        ),
                      ),
                    ],
                  ),
                ),

                if (!widget.compact) ...[
                  const SizedBox(width: 16),
                  Expanded(
                    flex: 10,
                    child: Text(
                      channel.rawGroupTitle ?? '—',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppType.body(
                        size: 13,
                        height: 1.2,
                        color: Colors.white.withValues(alpha: 0.5),
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  SizedBox(
                    width: 120,
                    child: Text(
                      channel.quality.label,
                      style: AppType.mono(
                        size: 10,
                        letterSpacingEm: 0.14,
                        color: AppColors.cyan.withValues(alpha: 0.85),
                      ),
                    ),
                  ),
                ],

                const SizedBox(width: 12),
                _FavoriteToggle(
                  isFavorite: channel.isFavorite,
                  visible: showAction || channel.isFavorite,
                  onTap: widget.onToggleFavorite,
                ),
                const SizedBox(width: 8),

                // Fades and slides in, matching the design's hover treatment.
                AnimatedOpacity(
                  opacity: showAction ? 1 : 0,
                  duration: const Duration(milliseconds: 220),
                  child: AnimatedSlide(
                    offset: Offset(showAction ? 0 : 0.18, 0),
                    duration: const Duration(milliseconds: 220),
                    curve: AppMotion.spatial,
                    child: AmberPlayChip(
                      onPressed: widget.onPlay,
                      size: widget.compact ? 32 : 34,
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
}

class _FavoriteToggle extends StatelessWidget {
  const _FavoriteToggle({
    required this.isFavorite,
    required this.visible,
    required this.onTap,
  });

  final bool isFavorite;
  final bool visible;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => AnimatedOpacity(
    opacity: visible ? 1 : 0,
    duration: const Duration(milliseconds: 200),
    child: Tooltip(
      message: isFavorite ? 'Quitar de Mi lista' : 'Añadir a Mi lista',
      child: Focusable(
        onTap: onTap,
        builder: (context, state) => Semantics(
          button: true,
          label: isFavorite ? 'Quitar de Mi lista' : 'Añadir a Mi lista',
          child: FocusRing(
            visible: state.focused,
            radius: AppRadius.control,
            child: SizedBox(
              width: 30,
              height: 30,
              child: Icon(
                isFavorite
                    ? Icons.bookmark_rounded
                    : Icons.bookmark_outline_rounded,
                size: 18,
                color: isFavorite
                    ? AppColors.amberLight
                    : Colors.white.withValues(alpha: 0.45),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
