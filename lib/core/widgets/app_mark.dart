import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// The Free IPTV Player app mark.
///
/// Renders the shipped icon artwork so the in-app logo, the Dock icon and the
/// store listing are literally the same image. The gradient square underneath
/// is kept as the fallback: if the asset ever fails to decode, the rail still
/// shows the design's mark rather than a broken-image glyph.
class AppMark extends StatelessWidget {
  const AppMark({this.size = 30, this.glow = true, super.key});

  final double size;

  /// The amber bloom the design puts under the mark.
  final bool glow;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      gradient: AppColors.amberGradient,
      borderRadius: BorderRadius.circular(size * 0.32),
      boxShadow: glow
          ? [
              BoxShadow(
                color: AppColors.amberGlow(0.45),
                blurRadius: size * 0.73,
                offset: Offset(0, size * 0.2),
              ),
            ]
          : null,
    ),
    clipBehavior: Clip.antiAlias,
    child: Image.asset(
      'assets/brand/app_mark.png',
      width: size,
      height: size,
      fit: BoxFit.cover,
      filterQuality: FilterQuality.medium,
      // The gradient container already is the fallback.
      errorBuilder: (context, error, stackTrace) => const SizedBox.shrink(),
    ),
  );
}

/// The mark paired with the wordmark, for onboarding and the settings header.
class AppLockup extends StatelessWidget {
  const AppLockup({this.markSize = 44, this.wordSize = 22, super.key});

  final double markSize;
  final double wordSize;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      AppMark(size: markSize),
      SizedBox(width: markSize * 0.36),
      Text(
        'Free IPTV Player',
        style: Theme.of(context).textTheme.displayLarge?.copyWith(
          fontSize: wordSize,
          letterSpacing: wordSize * -0.035,
          height: 1,
        ),
      ),
    ],
  );
}
