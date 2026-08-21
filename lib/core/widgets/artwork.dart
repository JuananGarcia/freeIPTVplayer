import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_typography.dart';

/// Cached remote artwork with the design's diagonal-hatch tinted placeholder.
///
/// IPTV logos are small, numerous and frequently dead links, so:
///  * every image goes through `cached_network_image`'s disk cache;
///  * decode size is capped, because a channel grid of 40 px logos should not
///    hold 1024 px bitmaps in memory;
///  * failures fall back to the tinted placeholder rather than a broken icon.
class Artwork extends StatelessWidget {
  const Artwork({
    required this.url,
    required this.seed,
    this.fit = BoxFit.cover,
    this.placeholderLabel,
    this.decodeWidth,
    this.gradientOverlay = true,
    super.key,
  });

  final String? url;

  /// Stable string (usually the title) that picks the placeholder tint.
  final String seed;

  final BoxFit fit;

  /// Monospaced caption shown on the placeholder, e.g. `[ póster 2:3 ]`.
  final String? placeholderLabel;

  /// Cap for the decoded bitmap width, in logical pixels.
  final int? decodeWidth;

  /// The design's `repeating-linear-gradient` hatch over the tint.
  final bool gradientOverlay;

  @override
  Widget build(BuildContext context) {
    final address = url?.trim();
    if (address == null || address.isEmpty || !address.startsWith('http')) {
      return _Placeholder(
        seed: seed,
        label: placeholderLabel,
        hatch: gradientOverlay,
      );
    }

    final ratio = MediaQuery.devicePixelRatioOf(context);

    return CachedNetworkImage(
      imageUrl: address,
      fit: fit,
      fadeInDuration: const Duration(milliseconds: 220),
      memCacheWidth: decodeWidth == null ? null : (decodeWidth! * ratio).round(),
      placeholder: (context, _) => _Placeholder(
        seed: seed,
        label: placeholderLabel,
        hatch: gradientOverlay,
      ),
      errorWidget: (context, _, _) => _Placeholder(
        seed: seed,
        label: placeholderLabel,
        hatch: gradientOverlay,
      ),
    );
  }
}

class _Placeholder extends StatelessWidget {
  const _Placeholder({required this.seed, this.label, this.hatch = true});

  final String seed;
  final String? label;
  final bool hatch;

  @override
  Widget build(BuildContext context) {
    final tint = AppColors.tintFor(seed);

    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [tint, AppColors.canvasTint],
          stops: const [0.0, 0.78],
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (hatch)
            const IgnorePointer(child: CustomPaint(painter: _HatchPainter())),
          if (label != null)
            Center(
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: Text(
                  label!,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppType.mono(
                    size: 9,
                    letterSpacingEm: 0.2,
                    color: Colors.white.withValues(alpha: 0.3),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// The 118°/122° hairline hatch the design lays over every artwork surface.
class _HatchPainter extends CustomPainter {
  const _HatchPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white.withValues(alpha: 0.055)
      ..strokeWidth = 2;

    // 122° from horizontal, repeating every 11 logical pixels.
    const spacing = 11.0;
    final diagonal = size.width + size.height;
    for (var offset = -size.height; offset < diagonal; offset += spacing) {
      canvas.drawLine(
        Offset(offset, 0),
        Offset(offset + size.height * 0.6, size.height),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_HatchPainter oldDelegate) => false;
}

/// The tinted, monogrammed square that stands in for a channel logo.
class ChannelLogo extends StatelessWidget {
  const ChannelLogo({
    required this.logoUrl,
    required this.monogram,
    required this.seed,
    this.size = 40,
    super.key,
  });

  final String? logoUrl;
  final String monogram;
  final String seed;
  final double size;

  @override
  Widget build(BuildContext context) {
    final tint = AppColors.tintFor(seed);
    final hasLogo = logoUrl != null && logoUrl!.startsWith('http');

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [tint, Colors.white.withValues(alpha: 0.03)],
        ),
        borderRadius: BorderRadius.circular(size * 0.28),
        border: Border.all(color: AppColors.borderSubtle),
      ),
      clipBehavior: Clip.antiAlias,
      child: hasLogo
          ? CachedNetworkImage(
              imageUrl: logoUrl!,
              fit: BoxFit.contain,
              memCacheWidth: (size * MediaQuery.devicePixelRatioOf(context))
                  .round(),
              fadeInDuration: const Duration(milliseconds: 180),
              placeholder: (context, _) => _Monogram(text: monogram, size: size),
              errorWidget: (context, _, _) =>
                  _Monogram(text: monogram, size: size),
            )
          : _Monogram(text: monogram, size: size),
    );
  }
}

class _Monogram extends StatelessWidget {
  const _Monogram({required this.text, required this.size});

  final String text;
  final double size;

  @override
  Widget build(BuildContext context) => Center(
    child: Text(
      text,
      maxLines: 1,
      overflow: TextOverflow.clip,
      style: AppType.mono(
        size: size * 0.27,
        letterSpacingEm: 0.04,
        color: Colors.white.withValues(alpha: 0.8),
      ),
    ),
  );
}
