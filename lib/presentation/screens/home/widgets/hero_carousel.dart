import 'dart:async';
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/artwork.dart';
import '../../../../core/widgets/app_buttons.dart';
import '../../../../core/widgets/focus_ring.dart';
import '../../../../core/widgets/focusable.dart';
import '../home_view_model.dart';

/// The home hero: a full-bleed artwork panel with a left-weighted scrim,
/// title, synopsis, primary actions and the design's dash indicators.
///
/// It auto-advances every 7 s, pausing while the pointer is over it so a user
/// reading a synopsis is never yanked to the next slide.
class HeroCarousel extends StatefulWidget {
  const HeroCarousel({
    required this.slides,
    required this.onPlay,
    required this.onAddToList,
    this.height = 360,
    this.compact = false,
    super.key,
  });

  final List<HeroSlide> slides;
  final ValueChanged<HeroSlide> onPlay;
  final ValueChanged<HeroSlide> onAddToList;
  final double height;

  /// Mobile variant: 9:13 artwork, no synopsis, single action.
  final bool compact;

  @override
  State<HeroCarousel> createState() => _HeroCarouselState();
}

class _HeroCarouselState extends State<HeroCarousel> {
  static const _interval = Duration(seconds: 7);

  int _index = 0;
  Timer? _timer;
  bool _paused = false;

  @override
  void initState() {
    super.initState();
    _restart();
  }

  @override
  void didUpdateWidget(HeroCarousel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_index >= widget.slides.length) _index = 0;
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _restart() {
    _timer?.cancel();
    if (widget.slides.length < 2) return;
    _timer = Timer.periodic(_interval, (_) {
      if (!mounted || _paused) return;
      setState(() => _index = (_index + 1) % widget.slides.length);
    });
  }

  void _select(int index) {
    setState(() => _index = index);
    _restart();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.slides.isEmpty) return const SizedBox.shrink();

    final slide = widget.slides[_index.clamp(0, widget.slides.length - 1)];

    return MouseRegion(
      onEnter: (_) => _paused = true,
      onExit: (_) => _paused = false,
      child: Container(
        height: widget.height,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(widget.compact ? 26 : 24),
          border: Border.all(color: AppColors.borderSubtle),
          boxShadow: const [
            BoxShadow(
              color: Color(0x8C000000),
              blurRadius: 90,
              offset: Offset(0, 40),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Artwork cross-fades between slides.
            //
            // VOD artwork is a 2:3 poster, but the desktop hero is ~4:1. A
            // plain `contain` leaves dead space either side, so the poster is
            // laid over a blurred, darkened copy of itself — the standard
            // treatment, and the only one that keeps portrait art looking
            // deliberate in a wide frame.
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 600),
              child: KeyedSubtree(
                key: ValueKey(slide.title),
                child: widget.compact
                    ? Artwork(
                        url: slide.artworkUrl,
                        seed: slide.title,
                        placeholderLabel: '[ hero 9:13 ]',
                      )
                    : Stack(
                        fit: StackFit.expand,
                        children: [
                          ImageFiltered(
                            imageFilter: ImageFilter.blur(
                              sigmaX: 40,
                              sigmaY: 40,
                              tileMode: TileMode.clamp,
                            ),
                            child: Artwork(
                              url: slide.artworkUrl,
                              seed: slide.title,
                              placeholderLabel: null,
                            ),
                          ),
                          ColoredBox(
                            color: AppColors.canvas.withValues(alpha: 0.45),
                          ),
                          // The crisp poster, anchored right so the title
                          // block on the left stays clear of it.
                          Align(
                            alignment: const Alignment(0.42, 0),
                            child: AspectRatio(
                              aspectRatio: 2 / 3,
                              child: Artwork(
                                url: slide.artworkUrl,
                                seed: slide.title,
                                fit: BoxFit.cover,
                                placeholderLabel: '[ hero artwork ]',
                              ),
                            ),
                          ),
                        ],
                      ),
              ),
            ),
            // Amber wash from the top-right, as in the design.
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: const Alignment(0.8, -0.6),
                  radius: 1.1,
                  colors: [
                    AppColors.amberDeep.withValues(alpha: 0.35),
                    Colors.transparent,
                  ],
                  stops: const [0.0, 0.7],
                ),
              ),
            ),
            // Readability scrim: strong on the left on desktop, bottom-up on
            // mobile where the text sits under the artwork.
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: widget.compact
                    ? LinearGradient(
                        begin: Alignment.bottomCenter,
                        end: Alignment.topCenter,
                        colors: [
                          AppColors.canvas.withValues(alpha: 0.95),
                          AppColors.canvas.withValues(alpha: 0.15),
                        ],
                        stops: const [0.06, 0.6],
                      )
                    : LinearGradient(
                        colors: [
                          AppColors.canvas.withValues(alpha: 0.92),
                          AppColors.canvas.withValues(alpha: 0.72),
                          AppColors.canvas.withValues(alpha: 0.10),
                        ],
                        stops: const [0.0, 0.42, 1.0],
                      ),
              ),
            ),
            Padding(
              padding: EdgeInsets.all(widget.compact ? 20 : 40),
              child: widget.compact
                  ? _CompactContent(slide: slide, onPlay: widget.onPlay)
                  : _WideContent(
                      slide: slide,
                      onPlay: widget.onPlay,
                      onAddToList: widget.onAddToList,
                      indicators: _Indicators(
                        count: widget.slides.length,
                        index: _index,
                        onSelect: _select,
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _WideContent extends StatelessWidget {
  const _WideContent({
    required this.slide,
    required this.onPlay,
    required this.onAddToList,
    required this.indicators,
  });

  final HeroSlide slide;
  final ValueChanged<HeroSlide> onPlay;
  final ValueChanged<HeroSlide> onAddToList;
  final Widget indicators;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.end,
    children: [
      Expanded(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.end,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  if (slide.isLive) ...[
                    const LiveBadge(),
                    const SizedBox(width: 10),
                  ],
                  Flexible(
                    child: MonoLabel(
                      slide.meta,
                      size: 11,
                      letterSpacingEm: 0.14,
                      color: Colors.white.withValues(alpha: 0.45),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Text(
                slide.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppType.display(
                  size: 56,
                  letterSpacingEm: -0.038,
                  height: 0.96,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                slide.description,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: AppType.body(size: 15, color: AppColors.foregroundMuted),
              ),
              const SizedBox(height: 22),
              Row(
                children: [
                  AmberButton(
                    label: slide.isLive ? 'Ver ahora' : 'Reproducir',
                    onPressed: slide.media == null ? null : () => onPlay(slide),
                  ),
                  const SizedBox(width: 12),
                  GhostButton(
                    label: 'Mi lista',
                    icon: Icons.add_rounded,
                    onPressed: () => onAddToList(slide),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
      Padding(
        padding: const EdgeInsets.only(bottom: 8, left: 30),
        child: indicators,
      ),
    ],
  );
}

class _CompactContent extends StatelessWidget {
  const _CompactContent({required this.slide, required this.onPlay});

  final HeroSlide slide;
  final ValueChanged<HeroSlide> onPlay;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisAlignment: MainAxisAlignment.end,
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      if (slide.isLive) const LiveBadge() else MonoLabel(slide.meta, size: 9),
      const SizedBox(height: 12),
      Text(
        slide.title,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: AppType.display(size: 30, letterSpacingEm: -0.03, height: 1.02),
      ),
      const SizedBox(height: 14),
      AmberButton(
        label: slide.isLive ? 'Ver ahora' : 'Reproducir',
        onPressed: slide.media == null ? null : () => onPlay(slide),
      ),
    ],
  );
}

/// The design's dash indicators: 26 × 4 px, cyan and glowing when active.
class _Indicators extends StatelessWidget {
  const _Indicators({
    required this.count,
    required this.index,
    required this.onSelect,
  });

  final int count;
  final int index;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    if (count < 2) return const SizedBox.shrink();

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < count; i++)
          Padding(
            padding: const EdgeInsets.only(left: 7),
            child: Focusable(
              onTap: () => onSelect(i),
              builder: (context, state) => Semantics(
                button: true,
                selected: i == index,
                label: 'Destacado ${i + 1}',
                child: FocusRing(
                  visible: state.focused,
                  radius: AppRadius.chipSmall,
                  child: AnimatedContainer(
                    duration: AppMotion.normal,
                    width: 26,
                    height: 4,
                    decoration: BoxDecoration(
                      color: i == index
                          ? AppColors.cyan
                          : Colors.white.withValues(alpha: 0.22),
                      borderRadius: BorderRadius.circular(2),
                      boxShadow: i == index
                          ? [
                              BoxShadow(
                                color: AppColors.cyanGlow(0.85),
                                blurRadius: 14,
                              ),
                            ]
                          : null,
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
