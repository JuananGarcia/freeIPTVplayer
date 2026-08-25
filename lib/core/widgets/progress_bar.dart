import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_theme.dart';

/// The thin cyan bar across the bottom of a "Continuar viendo" still.
class ProgressStripe extends StatelessWidget {
  const ProgressStripe({required this.fraction, this.height = 3, super.key});

  final double fraction;
  final double height;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: height,
    child: Stack(
      children: [
        Positioned.fill(
          child: ColoredBox(color: Colors.white.withValues(alpha: 0.12)),
        ),
        FractionallySizedBox(
          widthFactor: fraction.clamp(0.0, 1.0),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: AppColors.cyan,
              boxShadow: [
                BoxShadow(color: AppColors.cyanGlow(0.9), blurRadius: 14),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}

/// The player's scrub bar: inset track, glowing cyan fill, white knob.
///
/// Drag and tap both seek; the knob only appears when the media is seekable,
/// so live streams show a static "en directo" track instead.
///
/// Deliberately left as a pure-gesture surface, not a focus stop: its
/// `GestureDetector` is a drag control, and seeking on a television already
/// has a dedicated D-pad path (left/right skip, wired in `player_controls`'s
/// transport bar). Turning the scrub itself into a focus stop would give a
/// remote a second, redundant way to do the same thing.
class ScrubBar extends StatefulWidget {
  const ScrubBar({
    required this.fraction,
    required this.onSeek,
    this.enabled = true,
    this.height = 10,
    super.key,
  });

  final double fraction;

  /// Called with a 0–1 position on tap and while dragging.
  final ValueChanged<double> onSeek;

  final bool enabled;
  final double height;

  @override
  State<ScrubBar> createState() => _ScrubBarState();
}

class _ScrubBarState extends State<ScrubBar> {
  double? _dragFraction;
  bool _hovered = false;

  double get _shown => (_dragFraction ?? widget.fraction).clamp(0.0, 1.0);

  void _update(Offset localPosition, double width) {
    if (!widget.enabled || width <= 0) return;
    final fraction = (localPosition.dx / width).clamp(0.0, 1.0);
    setState(() => _dragFraction = fraction);
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final width = constraints.maxWidth;
      final knobSize = widget.height * 1.8;

      return MouseRegion(
        cursor: widget.enabled ? SystemMouseCursors.click : MouseCursor.defer,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (details) => _update(details.localPosition, width),
          onTapUp: (_) {
            if (_dragFraction != null) widget.onSeek(_dragFraction!);
            setState(() => _dragFraction = null);
          },
          onHorizontalDragUpdate: (details) =>
              _update(details.localPosition, width),
          onHorizontalDragEnd: (_) {
            if (_dragFraction != null) widget.onSeek(_dragFraction!);
            setState(() => _dragFraction = null);
          },
          child: SizedBox(
            height: knobSize + 6,
            child: Stack(
              alignment: Alignment.centerLeft,
              clipBehavior: Clip.none,
              children: [
                // Inset track.
                Container(
                  height: widget.height,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.black.withValues(alpha: 0.5),
                        Colors.white.withValues(alpha: 0.045),
                      ],
                    ),
                    borderRadius: const BorderRadius.all(AppRadius.pill),
                    border: Border(
                      bottom: BorderSide(
                        color: Colors.white.withValues(alpha: 0.09),
                      ),
                    ),
                  ),
                ),
                // Cyan fill.
                FractionallySizedBox(
                  widthFactor: _shown,
                  child: Container(
                    height: widget.height,
                    decoration: BoxDecoration(
                      gradient: AppColors.cyanProgressGradient,
                      borderRadius: const BorderRadius.all(AppRadius.pill),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.cyanGlow(0.55),
                          blurRadius: 18,
                        ),
                      ],
                    ),
                  ),
                ),
                // Knob.
                if (widget.enabled)
                  Positioned(
                    left: (width * _shown) - knobSize / 2,
                    child: AnimatedScale(
                      scale: _hovered || _dragFraction != null ? 1.15 : 1.0,
                      duration: AppMotion.fast,
                      child: Container(
                        width: knobSize,
                        height: knobSize,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: const LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [Color(0xFFFFFFFF), Color(0xFFCFEFF6)],
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: AppColors.cyanGlow(0.9),
                              blurRadius: 22,
                            ),
                            const BoxShadow(
                              color: Color(0x99000000),
                              blurRadius: 12,
                              offset: Offset(0, 4),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
    },
  );
}

/// The player's compact volume slider.
///
/// Also left as pure gesture: volume already has a D-pad path (up/down, per
/// the "Atajos de teclado" panel in Ajustes), so this drag surface does not
/// need to double as a focus stop.
class VolumeSlider extends StatelessWidget {
  const VolumeSlider({
    required this.volume,
    required this.onChanged,
    this.width = 92,
    super.key,
  });

  /// 0–100.
  final double volume;
  final ValueChanged<double> onChanged;
  final double width;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: width,
    child: LayoutBuilder(
      builder: (context, constraints) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (d) => onChanged(
          (d.localPosition.dx / constraints.maxWidth * 100).clamp(0, 100),
        ),
        onHorizontalDragUpdate: (d) => onChanged(
          (d.localPosition.dx / constraints.maxWidth * 100).clamp(0, 100),
        ),
        child: SizedBox(
          height: 16,
          child: Stack(
            alignment: Alignment.centerLeft,
            clipBehavior: Clip.none,
            children: [
              Container(
                height: 5,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.12),
                  borderRadius: const BorderRadius.all(AppRadius.pill),
                ),
              ),
              FractionallySizedBox(
                widthFactor: (volume / 100).clamp(0.0, 1.0),
                child: Container(
                  height: 5,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.8),
                    borderRadius: const BorderRadius.all(AppRadius.pill),
                  ),
                ),
              ),
              Positioned(
                left: constraints.maxWidth * (volume / 100).clamp(0.0, 1.0) - 6,
                child: Container(
                  width: 12,
                  height: 12,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white,
                    boxShadow: [
                      BoxShadow(
                        color: Color(0x99000000),
                        blurRadius: 8,
                        offset: Offset(0, 2),
                      ),
                    ],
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
