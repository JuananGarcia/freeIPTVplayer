import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';

/// The mobile gesture layer: brightness on the left half, volume on the
/// right, horizontal scrub anywhere, double-tap to skip.
///
/// Brightness is reported through [onBrightnessDelta] rather than applied
/// here — the platform channel for screen brightness is not part of this
/// widget's job, and a host app may want to route it elsewhere. When no
/// handler is supplied the left half still shows the HUD so the gesture is
/// discoverable, but nothing is changed.
class PlayerGestures extends StatefulWidget {
  const PlayerGestures({
    required this.onTap,
    required this.onDoubleTapLeft,
    required this.onDoubleTapRight,
    required this.onVolumeDelta,
    required this.onSeekDelta,
    required this.onWake,
    this.onBrightnessDelta,
    this.enableTouchGestures = true,
    super.key,
  });

  final VoidCallback onTap;
  final VoidCallback onDoubleTapLeft;
  final VoidCallback onDoubleTapRight;

  /// Called with a delta in volume points (0–100 scale).
  final ValueChanged<double> onVolumeDelta;

  /// Called with a delta in seconds.
  final ValueChanged<double> onSeekDelta;

  final VoidCallback onWake;

  /// Called with a delta in the 0–1 brightness scale.
  final ValueChanged<double>? onBrightnessDelta;

  /// Off on desktop, where drags on the video would fight window dragging.
  final bool enableTouchGestures;

  @override
  State<PlayerGestures> createState() => _PlayerGesturesState();
}

class _PlayerGesturesState extends State<PlayerGestures> {
  _HudMode? _hud;
  double _hudValue = 0;
  double _seekAccumulator = 0;

  /// Full-height drag = one full sweep of volume / brightness.
  static const double _verticalSensitivity = 1.4;

  /// Full-width drag ≈ 90 s of seeking.
  static const double _seekSecondsPerScreen = 90;

  bool _isLeftHalf(Offset position, double width) => position.dx < width / 2;

  void _showHud(_HudMode mode, double value) {
    setState(() {
      _hud = mode;
      _hudValue = value.clamp(0, 1);
    });
  }

  void _hideHud() {
    if (_hud != null) setState(() => _hud = null);
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final size = constraints.biggest;

      return Stack(
        fit: StackFit.expand,
        children: [
          GestureDetector(
            behavior: HitTestBehavior.translucent,
            onTap: widget.onTap,
            onDoubleTapDown: widget.enableTouchGestures
                ? (details) {
                    widget.onWake();
                    if (_isLeftHalf(details.localPosition, size.width)) {
                      widget.onDoubleTapLeft();
                    } else {
                      widget.onDoubleTapRight();
                    }
                  }
                : null,
            // A no-op onDoubleTap is required for onDoubleTapDown to fire.
            onDoubleTap: widget.enableTouchGestures ? () {} : null,

            onVerticalDragStart: widget.enableTouchGestures
                ? (details) => widget.onWake()
                : null,
            onVerticalDragUpdate: widget.enableTouchGestures
                ? (details) {
                    final fraction =
                        -details.delta.dy / size.height * _verticalSensitivity;
                    if (_isLeftHalf(details.localPosition, size.width)) {
                      final handler = widget.onBrightnessDelta;
                      handler?.call(fraction);
                      _showHud(
                        _HudMode.brightness,
                        (_hudValue + fraction).clamp(0, 1),
                      );
                    } else {
                      widget.onVolumeDelta(fraction * 100);
                      _showHud(
                        _HudMode.volume,
                        (_hudValue + fraction).clamp(0, 1),
                      );
                    }
                  }
                : null,
            onVerticalDragEnd: widget.enableTouchGestures
                ? (_) => _hideHud()
                : null,
            onVerticalDragCancel: widget.enableTouchGestures ? _hideHud : null,

            onHorizontalDragStart: widget.enableTouchGestures
                ? (_) {
                    _seekAccumulator = 0;
                    widget.onWake();
                  }
                : null,
            onHorizontalDragUpdate: widget.enableTouchGestures
                ? (details) {
                    _seekAccumulator +=
                        details.delta.dx / size.width * _seekSecondsPerScreen;
                    setState(() {
                      _hud = _HudMode.seek;
                      _hudValue = _seekAccumulator;
                    });
                  }
                : null,
            onHorizontalDragEnd: widget.enableTouchGestures
                ? (_) {
                    if (_seekAccumulator.abs() >= 1) {
                      widget.onSeekDelta(_seekAccumulator);
                    }
                    _seekAccumulator = 0;
                    _hideHud();
                  }
                : null,
          ),

          if (_hud != null)
            Center(child: _GestureHud(mode: _hud!, value: _hudValue)),
        ],
      );
    },
  );
}

enum _HudMode { volume, brightness, seek }

/// The glass readout shown while a gesture is in flight.
class _GestureHud extends StatelessWidget {
  const _GestureHud({required this.mode, required this.value});

  final _HudMode mode;

  /// 0–1 for volume/brightness, signed seconds for seek.
  final double value;

  @override
  Widget build(BuildContext context) {
    final (icon, label) = switch (mode) {
      _HudMode.volume => (
        value <= 0.01 ? Icons.volume_off_rounded : Icons.volume_up_rounded,
        '${(value * 100).round()}%',
      ),
      _HudMode.brightness => (
        Icons.brightness_6_rounded,
        '${(value * 100).round()}%',
      ),
      _HudMode.seek => (
        value >= 0 ? Icons.fast_forward_rounded : Icons.fast_rewind_rounded,
        '${value >= 0 ? '+' : '−'}${value.abs().round()} s',
      ),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 16),
      decoration: BoxDecoration(
        color: AppColors.canvasDeep.withValues(alpha: 0.78),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.borderStrong),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 26, color: Colors.white.withValues(alpha: 0.9)),
          const SizedBox(height: 10),
          Text(
            label,
            style: AppType.mono(
              size: 13,
              letterSpacingEm: 0.06,
              color: Colors.white.withValues(alpha: 0.9),
            ),
          ),
          if (mode != _HudMode.seek) ...[
            const SizedBox(height: 12),
            SizedBox(
              width: 120,
              height: 4,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(2),
                child: LinearProgressIndicator(
                  value: value.clamp(0, 1),
                  backgroundColor: Colors.white.withValues(alpha: 0.15),
                  valueColor: const AlwaysStoppedAnimation(AppColors.cyan),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
