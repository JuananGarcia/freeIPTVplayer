import 'package:flutter/material.dart';

/// Colour tokens transcribed from the "Spatial IPTV" design canvas.
///
/// The palette is intentionally dark-only: the whole system is built on top of
/// a near-black canvas with translucent "glass" layers, an incandescent amber
/// accent and a cyan signal colour reserved for progress / live indicators.
abstract final class AppColors {
  // --- Canvas -------------------------------------------------------------
  /// Page background (`#08080A`).
  static const canvas = Color(0xFF08080A);

  /// Deepest surface, used behind the video player (`#050506`).
  static const canvasDeep = Color(0xFF050506);

  /// Bottom colour of the diagonal artwork gradients (`#0A0A0C`).
  static const canvasTint = Color(0xFF0A0A0C);

  // --- Foreground ---------------------------------------------------------
  static const foreground = Color(0xFFF5F5F7);
  static const foregroundStrong = Color(0xFFFFFFFF);
  static Color get foregroundMuted => Colors.white.withValues(alpha: 0.60);
  static Color get foregroundFaint => Colors.white.withValues(alpha: 0.42);
  static Color get foregroundGhost => Colors.white.withValues(alpha: 0.32);

  // --- Glass layers -------------------------------------------------------
  /// Sidebar / rail fill (`rgba(255,255,255,0.035)`).
  static Color get glassRail => Colors.white.withValues(alpha: 0.035);

  /// Standard panel fill (`rgba(255,255,255,0.045)`).
  static Color get glassPanel => Colors.white.withValues(alpha: 0.045);

  /// Raised glass, e.g. player control bar (`rgba(255,255,255,0.055)`).
  static Color get glassRaised => Colors.white.withValues(alpha: 0.055);

  /// Interactive chip at rest (`rgba(255,255,255,0.06)`).
  static Color get glassChip => Colors.white.withValues(alpha: 0.06);

  /// Interactive chip hovered (`rgba(255,255,255,0.11)`).
  static Color get glassChipHover => Colors.white.withValues(alpha: 0.11);

  /// Selected navigation item (`rgba(255,255,255,0.09)`).
  static Color get glassSelected => Colors.white.withValues(alpha: 0.09);

  // --- Hairlines ----------------------------------------------------------
  static Color get borderFaint => Colors.white.withValues(alpha: 0.05);
  static Color get borderSubtle => Colors.white.withValues(alpha: 0.09);
  static Color get borderStrong => Colors.white.withValues(alpha: 0.14);

  // --- Amber accent (primary action) -------------------------------------
  static const amberLight = Color(0xFFFFB800);
  static const amberDeep = Color(0xFFFF6B00);

  /// Text/icon colour that sits on top of the amber gradient.
  static const onAmber = Color(0xFF160B02);

  /// Soft amber used for "En directo" badge text.
  static const amberSoft = Color(0xFFFFB27A);

  static const amberGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [amberLight, amberDeep],
  );

  static Color amberGlow([double opacity = 0.40]) =>
      amberDeep.withValues(alpha: opacity);

  // --- Cyan signal (progress, live, language) -----------------------------
  static const cyan = Color(0xFF00E5FF);
  static const cyanBright = Color(0xFF8CEEFF);

  static Color cyanGlow([double opacity = 0.55]) =>
      cyan.withValues(alpha: opacity);

  static LinearGradient get cyanProgressGradient => LinearGradient(
    colors: [cyan.withValues(alpha: 0.5), cyan],
  );

  // --- Artwork placeholder tints -----------------------------------------
  /// Deterministic tints used when a channel/poster has no artwork, so the
  /// grid still reads as the spatial design instead of grey boxes.
  static const placeholderTints = <Color>[
    Color(0xFF2A160A),
    Color(0xFF0E1A22),
    Color(0xFF241408),
    Color(0xFF171024),
    Color(0xFF0B1A15),
    Color(0xFF101828),
    Color(0xFF1E0C0C),
    Color(0xFF231708),
    Color(0xFF0D1A20),
    Color(0xFF12102A),
  ];

  /// Picks a stable tint for [seed] so the same title always renders the same.
  static Color tintFor(String seed) {
    if (seed.isEmpty) return placeholderTints.first;
    var hash = 0;
    for (final unit in seed.codeUnits) {
      hash = (hash * 31 + unit) & 0x7FFFFFFF;
    }
    return placeholderTints[hash % placeholderTints.length];
  }
}
