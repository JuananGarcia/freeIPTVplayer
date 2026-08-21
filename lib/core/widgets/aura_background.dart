import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// One of the design's slowly drifting radial glows.
class AuraBlob {
  const AuraBlob({
    required this.alignment,
    required this.size,
    required this.color,
    this.opacity = 0.20,
    this.reverse = false,
    this.periodSeconds = 22,
  });

  /// Position of the blob's centre, in `Alignment` space.
  final Alignment alignment;

  final Size size;
  final Color color;
  final double opacity;

  /// Drifts along the mirrored path, so two blobs never move in lockstep.
  final bool reverse;

  final int periodSeconds;
}

/// The ambient backdrop every screen sits on: near-black canvas with a couple
/// of large, blurred, slowly drifting colour fields.
///
/// The drift is a 22–28 s translate+scale loop, matching the design's
/// `auraDrift` keyframes. It is deliberately cheap — no blur filter, just
/// oversized radial gradients, which is what keeps it smooth on mobile.
class AuraBackground extends StatefulWidget {
  const AuraBackground({
    required this.child,
    this.blobs = defaultBlobs,
    this.background = AppColors.canvas,
    this.animate = true,
    super.key,
  });

  final Widget child;
  final List<AuraBlob> blobs;
  final Color background;

  /// Disabled behind the player, where nothing should compete with the video.
  final bool animate;

  static const defaultBlobs = [
    AuraBlob(
      alignment: Alignment(0.55, -1.35),
      size: Size(900, 700),
      color: AppColors.amberDeep,
      periodSeconds: 22,
    ),
    AuraBlob(
      alignment: Alignment(-1.1, 1.2),
      size: Size(760, 620),
      color: AppColors.cyan,
      opacity: 0.12,
      reverse: true,
      periodSeconds: 28,
    ),
  ];

  @override
  State<AuraBackground> createState() => _AuraBackgroundState();
}

class _AuraBackgroundState extends State<AuraBackground>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    // Created here, not in a `late final` initializer: a lazily-created
    // ticker resolves its TickerMode too late and asserts on teardown.
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 60),
    );
    if (widget.animate) _controller.repeat();
  }

  @override
  void didUpdateWidget(AuraBackground oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.animate && !_controller.isAnimating) {
      _controller.repeat();
    } else if (!widget.animate && _controller.isAnimating) {
      _controller.stop();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Respect the platform's reduce-motion setting: the drift is decorative.
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    return ColoredBox(
      color: widget.background,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (!reduceMotion)
            RepaintBoundary(
              child: AnimatedBuilder(
                animation: _controller,
                builder: (context, _) => CustomPaint(
                  painter: _AuraPainter(
                    blobs: widget.blobs,
                    time: _controller.value * 60,
                  ),
                ),
              ),
            )
          else
            CustomPaint(
              painter: _AuraPainter(blobs: widget.blobs, time: 0),
            ),
          widget.child,
        ],
      ),
    );
  }
}

class _AuraPainter extends CustomPainter {
  const _AuraPainter({required this.blobs, required this.time});

  final List<AuraBlob> blobs;

  /// Elapsed seconds; each blob maps it onto its own period.
  final double time;

  @override
  void paint(Canvas canvas, Size size) {
    for (final blob in blobs) {
      final phase = (time / blob.periodSeconds) % 1.0;
      // 0 → 0.5 → 1 travels out and back, like the CSS keyframes.
      final wave = math.sin(phase * 2 * math.pi);
      final direction = blob.reverse ? -1.0 : 1.0;

      final scale = 1.0 + 0.08 * wave.abs() * direction.abs();
      final dx = 0.04 * size.width * wave * direction;
      final dy = -0.03 * size.height * wave * direction;

      final width = blob.size.width * scale;
      final height = blob.size.height * scale;

      final center = Offset(
        size.width / 2 * (1 + blob.alignment.x) + dx,
        size.height / 2 * (1 + blob.alignment.y) + dy,
      );

      final rect = Rect.fromCenter(
        center: center,
        width: width,
        height: height,
      );

      final paint = Paint()
        ..shader = RadialGradient(
          colors: [
            blob.color.withValues(alpha: blob.opacity),
            blob.color.withValues(alpha: 0),
          ],
          stops: const [0.0, 0.72],
        ).createShader(rect);

      canvas.drawOval(rect, paint);
    }
  }

  @override
  bool shouldRepaint(_AuraPainter oldDelegate) =>
      oldDelegate.time != time || oldDelegate.blobs != blobs;
}
