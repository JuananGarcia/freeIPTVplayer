import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_typography.dart';
import '../../core/widgets/app_buttons.dart';
import '../providers/channel_providers.dart';
import '../widgets/playlist_switcher.dart';

/// The 74 px desktop header: live clock, weekday, and a channel counter with
/// a pulsing cyan dot.
class AppTopBar extends ConsumerWidget {
  const AppTopBar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final counts = ref.watch(categoryCountsProvider);
    final total = counts.maybeWhen(
      data: (map) => map.values.fold<int>(0, (sum, n) => sum + n),
      orElse: () => 0,
    );

    return SizedBox(
      height: AppSpacing.topBarHeight,
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(color: AppColors.borderFaint),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 34),
          // `spaceBetween` (rather than a `Spacer`) deliberately keeps this
          // Row down to a single flexible participant: the left cluster
          // below. A `Spacer` would be a second flex child competing for the
          // same free-space pool, which would both throw off the even
          // right-alignment of the counter and, when the clock/switcher
          // cluster is squeezed to zero, still leave the Spacer claiming its
          // share of space that the cluster actually needed.
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              // The clock's weekday label and the playlist switcher's name
              // are the two pieces of unbounded-length text in this bar — a
              // long weekday (today's locale can render "MIÉRCOLES, 26 AGO")
              // or a long playlist name can together want more width than a
              // squeezed television has after the overscan margin. Flexible
              // gives this cluster a real (bounded) width budget instead of
              // the unbounded one non-flex Row children get, and FittedBox
              // scales the cluster down to fit that budget instead of
              // overflowing. At comfortable widths the cluster's natural
              // size is already smaller than its budget, so FittedBox
              // reports it unscaled and nothing changes from before.
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const LiveClock(),
                      const SizedBox(width: 20),
                      const PlaylistSwitcher(),
                    ],
                  ),
                ),
              ),
              _ChannelCounter(count: total),
            ],
          ),
        ),
      ),
    );
  }
}

/// Ticking clock and weekday, in the design's display + mono pairing.
class LiveClock extends StatefulWidget {
  const LiveClock({this.timeSize = 26, this.stacked = false, super.key});

  final double timeSize;

  /// Mobile stacks the weekday under the time instead of beside it.
  final bool stacked;

  @override
  State<LiveClock> createState() => _LiveClockState();
}

class _LiveClockState extends State<LiveClock> {
  late Timer _timer;
  DateTime _now = DateTime.now();

  @override
  void initState() {
    super.initState();
    // Minute resolution is all the design shows; ticking per second would
    // rebuild for nothing.
    _timer = Timer.periodic(const Duration(seconds: 20), (_) {
      if (mounted) setState(() => _now = DateTime.now());
    });
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final time = DateFormat.Hm('es_ES').format(_now);
    final weekday = DateFormat('EEEE, d MMM', 'es_ES').format(_now);

    final timeWidget = Text(
      time,
      style: AppType.display(
        size: widget.timeSize,
        weight: FontWeight.w500,
        letterSpacingEm: -0.02,
      ),
    );
    final weekdayWidget = MonoLabel(
      weekday,
      size: widget.stacked ? 10 : 11,
      letterSpacingEm: 0.14,
      color: Colors.white.withValues(alpha: 0.38),
    );

    if (widget.stacked) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [timeWidget, const SizedBox(height: 5), weekdayWidget],
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      mainAxisSize: MainAxisSize.min,
      children: [timeWidget, const SizedBox(width: 10), weekdayWidget],
    );
  }
}

/// `1 284 CANALES · 4K` with the design's pulsing cyan dot.
class _ChannelCounter extends StatefulWidget {
  const _ChannelCounter({required this.count});

  final int count;

  @override
  State<_ChannelCounter> createState() => _ChannelCounterState();
}

class _ChannelCounterState extends State<_ChannelCounter>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse;

  @override
  void initState() {
    super.initState();
    // Built here rather than in a `late final` field initializer: the field
    // would be created lazily during the first build, before the ticker mode
    // inherited widget has been resolved, which trips an assertion on
    // teardown.
    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.count == 0) return const SizedBox.shrink();

    final formatted = NumberFormat.decimalPattern('es_ES').format(widget.count);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.045),
        borderRadius: const BorderRadius.all(AppRadius.pill),
        border: Border.all(color: AppColors.borderSubtle),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          FadeTransition(
            opacity: Tween<double>(begin: 0.55, end: 1).animate(_pulse),
            child: Container(
              width: 6,
              height: 6,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.cyan,
                boxShadow: [
                  BoxShadow(color: AppColors.cyan, blurRadius: 10),
                ],
              ),
            ),
          ),
          const SizedBox(width: 8),
          MonoLabel(
            '$formatted canales',
            size: 11,
            letterSpacingEm: 0.1,
            color: Colors.white.withValues(alpha: 0.55),
          ),
        ],
      ),
    );
  }
}
