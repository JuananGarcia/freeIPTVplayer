import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/app_buttons.dart';
import '../../../../core/widgets/focus_ring.dart';
import '../../../../core/widgets/focusable.dart';
import '../../../../domain/entities/playable_media.dart';
import '../../../providers/live_sports_providers.dart';
import '../../../providers/platform_providers.dart';
import '../../../widgets/carousel_row.dart';
import '../home_view_model.dart';

/// `FocusRing`'s non-strong border width (1.5) on both sides: a
/// `BoxDecoration`'s `padding` getter returns `border.dimensions`, so
/// `Container`/`AnimatedContainer` treat a border as real outward padding,
/// not paint-only decoration. Anything sized to an exact external budget
/// (like `_EventCard`'s image area, below) has to give this back.
const _focusRingInset = 3.0;

/// "Deportes en directo" — the ranked live sports channels, one tap from air.
class LiveSportsRow extends ConsumerWidget {
  const LiveSportsRow({required this.gutter, required this.compact, super.key});

  final double gutter;
  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final events = ref.watch(liveSportsProvider).valueOrNull ?? const [];
    if (events.isEmpty) return const SizedBox.shrink();

    final cardWidth = compact ? 230.0 : 280.0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(gutter, 34, gutter, 0),
          child: Row(
            children: [
              const _PulseDot(),
              const SizedBox(width: 10),
              Expanded(
                child: SectionHeader(
                  title: 'Deportes en directo',
                  titleSize: compact ? 16 : 22,
                  trailing: '${events.length} canales',
                ),
              ),
            ],
          ),
        ),
        CarouselRow(
          height: cardWidth * 0.44 + 74,
          padding: EdgeInsets.fromLTRB(gutter, 18, gutter, 10),
          gap: compact ? 14 : 18,
          tvMode: ref.watch(deviceClassProvider).isTv,
          itemCount: events.length,
          itemBuilder: (context, index) => _EventCard(
            event: events[index],
            width: cardWidth,
            onTap: () =>
                ref.play(PlayableMedia.fromChannel(events[index].channel)),
          ),
        ),
      ],
    );
  }
}

/// A single sports event card — the whole card is one focus stop (playing
/// the event); the `AmberPlayChip` inside is a decorative echo of that same
/// action, so it is excluded from focus traversal (matching `PosterCard`'s
/// treatment of the same pattern in `media_cards.dart`).
class _EventCard extends StatelessWidget {
  const _EventCard({
    required this.event,
    required this.width,
    required this.onTap,
  });

  final LiveSportsEvent event;
  final double width;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final channel = event.channel;

    return SizedBox(
      width: width,
      child: Focusable(
        onTap: onTap,
        builder: (context, state) => AnimatedSlide(
          offset: Offset(0, state.active ? -0.04 : 0),
          duration: AppMotion.slow,
          curve: AppMotion.spatial,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              FocusRing(
                visible: state.focused,
                radius: AppRadius.card,
                // `height - _focusRingInset`: `BoxDecoration.padding`
                // returns `border.dimensions`, so `FocusRing`'s own
                // `Container` really does add its (non-strong, 1.5 px)
                // border as outward padding around its child rather than
                // just painting over it. `CarouselRow` gives this card a
                // fixed slot (`cardWidth * 0.44 + 74`, computed in the
                // parent), so without this the ring's 3 px pushes the
                // column 3 px past that budget every time.
                child: AnimatedContainer(
                  duration: AppMotion.slow,
                  height: width * 0.44 - _focusRingInset,
                  decoration: BoxDecoration(
                    borderRadius: const BorderRadius.all(AppRadius.card),
                    border: Border.all(
                      color: state.active
                          ? AppColors.amberDeep.withValues(alpha: 0.5)
                          : AppColors.borderSubtle,
                    ),
                    boxShadow: state.active
                        ? [
                            BoxShadow(
                              color: AppColors.amberGlow(0.35),
                              blurRadius: 40,
                              offset: const Offset(0, 16),
                            ),
                          ]
                        : null,
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      // A tinted field, and deliberately no channel logo.
                      //
                      // Provider logos arrive at wildly different aspect
                      // ratios and half of them sit on opaque white, so a row
                      // of them reads as noise rather than a set. The card
                      // already carries the competition, the channel and the
                      // quality; dropping the artwork also spares eight image
                      // fetches and decodes every time the dashboard opens.
                      DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              AppColors.tintFor(event.competition),
                              AppColors.canvasTint,
                            ],
                          ),
                        ),
                      ),
                      DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.bottomLeft,
                            end: Alignment.topRight,
                            colors: [
                              AppColors.canvas.withValues(alpha: 0.85),
                              AppColors.canvas.withValues(alpha: 0.15),
                            ],
                          ),
                        ),
                      ),
                      Positioned(left: 12, top: 12, child: LiveBadge()),
                      Positioned(
                        right: 12,
                        top: 12,
                        child: Text(
                          channel.quality.label,
                          style: AppType.mono(
                            size: 9.5,
                            letterSpacingEm: 0.14,
                            color: AppColors.cyan.withValues(alpha: 0.9),
                          ),
                        ),
                      ),
                      Positioned(
                        left: 12,
                        right: 12,
                        bottom: 12,
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                event.competition,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppType.display(
                                  size: 19,
                                  weight: FontWeight.w600,
                                  letterSpacingEm: -0.025,
                                ),
                              ),
                            ),
                            AnimatedOpacity(
                              opacity: state.active ? 1 : 0.75,
                              duration: AppMotion.fast,
                              // Decorative echo of the card's own action —
                              // the card itself is already the focus stop,
                              // so this must not become a second one.
                              child: ExcludeFocus(
                                child: AmberPlayChip(
                                  size: 30,
                                  onPressed: onTap,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                channel.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppType.body(
                  size: 14,
                  weight: FontWeight.w500,
                  height: 1.2,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                channel.rawGroupTitle ?? channel.category.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppType.body(
                  size: 12,
                  height: 1.2,
                  color: AppColors.foregroundFaint,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The design's pulsing cyan presence dot, reused as a "live" marker.
class _PulseDot extends StatefulWidget {
  const _PulseDot();

  @override
  State<_PulseDot> createState() => _PulseDotState();
}

class _PulseDotState extends State<_PulseDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
    opacity: Tween<double>(begin: 0.5, end: 1).animate(_controller),
    child: Container(
      width: 8,
      height: 8,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: AppColors.amberDeep,
        boxShadow: [BoxShadow(color: AppColors.amberGlow(0.9), blurRadius: 12)],
      ),
    ),
  );
}
