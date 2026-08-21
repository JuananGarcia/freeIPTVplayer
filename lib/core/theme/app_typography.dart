import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'app_colors.dart';

/// Type scale from the design canvas.
///
/// Three families, each with a distinct job:
/// * **Bricolage Grotesque** — display headings, tight tracking, low leading.
/// * **Instrument Sans** — body copy and UI labels.
/// * **JetBrains Mono** — uppercase metadata, timecodes, counters.
abstract final class AppType {
  static TextStyle display({
    required double size,
    FontWeight weight = FontWeight.w600,
    double letterSpacingEm = -0.035,
    double height = 1.0,
    Color? color,
  }) => GoogleFonts.bricolageGrotesque(
    fontSize: size,
    fontWeight: weight,
    letterSpacing: size * letterSpacingEm,
    height: height,
    color: color ?? AppColors.foreground,
  );

  static TextStyle body({
    double size = 15,
    FontWeight weight = FontWeight.w400,
    double height = 1.55,
    Color? color,
  }) => GoogleFonts.instrumentSans(
    fontSize: size,
    fontWeight: weight,
    letterSpacing: size * -0.01,
    height: height,
    color: color ?? AppColors.foreground,
  );

  /// Uppercase monospaced label — the design's signature metadata treatment.
  static TextStyle mono({
    double size = 11,
    double letterSpacingEm = 0.16,
    FontWeight weight = FontWeight.w400,
    Color? color,
  }) => GoogleFonts.jetBrainsMono(
    fontSize: size,
    fontWeight: weight,
    letterSpacing: size * letterSpacingEm,
    color: color ?? AppColors.foregroundFaint,
  );

  static TextTheme textTheme() => TextTheme(
    displayLarge: display(size: 64),
    displayMedium: display(size: 56, letterSpacingEm: -0.038, height: 0.96),
    displaySmall: display(size: 34),
    headlineMedium: display(size: 30, letterSpacingEm: -0.03),
    headlineSmall: display(size: 26, letterSpacingEm: -0.03),
    titleLarge: display(size: 22, weight: FontWeight.w500, letterSpacingEm: -0.02),
    titleMedium: body(size: 17, weight: FontWeight.w600, height: 1.2),
    titleSmall: body(size: 15, weight: FontWeight.w500, height: 1.2),
    bodyLarge: body(size: 17, color: AppColors.foregroundMuted),
    bodyMedium: body(size: 15, color: AppColors.foregroundMuted),
    bodySmall: body(size: 13, color: AppColors.foregroundFaint),
    labelLarge: body(size: 15, weight: FontWeight.w600, height: 1.2),
    labelMedium: mono(size: 11),
    labelSmall: mono(size: 10, letterSpacingEm: 0.20),
  );
}
