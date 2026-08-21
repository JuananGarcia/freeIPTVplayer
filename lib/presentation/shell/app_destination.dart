import 'package:flutter/material.dart';

/// The app's top-level sections, in rail / tab-bar order.
enum AppDestination {
  home('Inicio', Icons.home_rounded, Icons.home_outlined),
  channels('Canales', Icons.live_tv_rounded, Icons.live_tv_outlined),
  vod('Cine', Icons.movie_rounded, Icons.movie_outlined),
  favorites('Mi lista', Icons.bookmark_rounded, Icons.bookmark_outline_rounded),
  settings('Ajustes', Icons.tune_rounded, Icons.tune_outlined);

  const AppDestination(this.label, this.selectedIcon, this.icon);

  final String label;
  final IconData selectedIcon;
  final IconData icon;

  /// The mobile tab bar shows four destinations; settings is reached from the
  /// header there, matching the design's four-slot pill.
  static const mobileTabs = [home, channels, vod, favorites];
}
