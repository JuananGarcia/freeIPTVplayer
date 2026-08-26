import 'package:flutter/widgets.dart';

/// Keeps content out of the strip a television crops.
///
/// Panels overscan by up to 5% of each edge and the app cannot detect how
/// much. Android's guidance for a ten-foot layout is a 48 dp horizontal and
/// 27 dp vertical margin, which is what this applies. Without it the rail
/// sits half off the left edge of a real set.
class TvSafeArea extends StatelessWidget {
  const TvSafeArea({required this.enabled, required this.child, super.key});

  final bool enabled;
  final Widget child;

  static const EdgeInsets insets = EdgeInsets.symmetric(
    horizontal: 48,
    vertical: 27,
  );

  @override
  Widget build(BuildContext context) =>
      enabled ? Padding(padding: insets, child: child) : child;
}
